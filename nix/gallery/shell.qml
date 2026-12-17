//@ pragma UseQApplication

pragma ComponentBehavior: Bound

import QtQuick
import QtTest
import Quickshell
import Quickshell.Io

import qs.generated
import qs.island
import qs.lock
import qs.services
import qs.theme
import qs.widgets

// The gallery's shell (`nix run .#gallery`, nix/gallery.nix): renders every
// scenario of gallery/scenarios.json to a PNG and quits. The services are
// fixtures (gallery/world.json, a scenario's `world` merged over it); the
// island, its views, the side strip and the lock screen are the shell's own
// files. One window holds a "screen" (Fixture-sized, by default 1920x1080):
// the island's surface across its top (its size is the island's output size
// in Theme), and for some scenarios the wallpaper and a window behind it,
// the idle dim or the lock screen.
//
// Not the real Island.qml: no layer surface, hover, auto-close or click
// catcher, so nothing changes the state while it renders; peeks are held
// (duration 0). The device pixel ratio comes from QT_SCALE_FACTOR (2x).
//
// A scenario: { name ("<state>/<scenario>"), desc, use (names of `sets`,
// world fragments merged in order), world, settings (merged
// over the settings file for this one), overrides (overrides.json's object
// for this one, in memory: Settings.loadOverrides; none: empty), warns (texts
// of the warnings it logs on purpose, e.g. a bad value's: the run doesn't
// fail on a log line holding one; gallery.nix reads expected-warnings.txt),
// target ("island", "screen" or
// "side"), context (wallpaper and window behind), fullscreenWindow (that
// window covers the screen), dim (the idle dim over it), lock ("main" or
// "side": the lock screen of the island's monitor or of another one), steps,
// late, looks }. Steps run
// in order once the island is back at rest:
//   ["open", mode]                   IslandState.open
//   ["peek", kind, data]             a held peek; for "notification" data is
//                                    { entry: <index in the history> }
//                                    (Fixture.peekData)
//   ["call", view, fn, args...]      a function of a view (IslandBody.panels
//                                    name, or "header")
//   ["callWith", view, fn, prop, i]  view.fn(view.prop[i]) (a row object)
//   ["set", view, prop, value]       a property of a view
//   ["type", text]                   text into the focused field
//   ["hover", spec]                  the pointer onto the item `spec` names:
//                                    { text } (a Text with that text) or
//                                    { prop, value } (prop may be a path like
//                                    "item.id"); with target "side" in the
//                                    side strip; the first visible one, depth
//                                    first, that the pointer can reach (not
//                                    0 wide or high, no ancestor at opacity
//                                    0: a row's folded actions); optional:
//                                    nth (the nth of all of them, from 0, top
//                                    to bottom then left to right; one inside
//                                    another counts once), in (a
//                                    spec: search only under what it names),
//                                    at ([fx, fy]: where on the item, as
//                                    fractions; [0.5, 0.5]), moves (2: a
//                                    second move 1 px on, which a HoverSelect
//                                    list takes as the pointer moving onto a
//                                    row: it selects)
//   ["press", spec]                  in `late` only: the button down on that
//                                    item, not released (a pressed look);
//                                    hover it in `steps` first. Released
//                                    before the next scenario. Not on a
//                                    power tile (held, it runs its hold)
//   ["key", name, mods]              a key pressed and released on the
//                                    focused item: name as in Qt.Key_<name>
//                                    ("Down", "F1", "A") or one character
//                                    ("?"); mods a list of "shift", "ctrl",
//                                    "alt", "meta". Not Escape: it closes
//                                    the island
//   ["scroll", view, y | "end"]      the view's first scrollable list
//   ["ring", { angle, lit }]         the lock ring's arc (it lights at a
//                                    random angle on a key press)
//   ["settle"]                       waits for animations and images
//   ["wait", ms]
// `late` steps run after the last settle, right before the grab (things
// with their own timers, like the lock ring's lit arc).
//
// `looks` (names from the `looks` table at the top of scenarios.json:
// light, classic, scale-min, scale-max, narrow, short, wide) are expanded
// before this shell reads the file (nix/gallery/expand.py): one more
// scenario per look, `<name>@<look>`, with the look's settings and world
// merged over the scenario's.
//
// Environment: GALLERY_OUT (run dir: raw/<name with / as __>.png, run.json,
// tokens.json), GALLERY_ONLY (a comma list of scenario names and prefixes
// ending in /; empty: all), GALLERY_HOLD=1 (no walk; IPC `gallery` shows
// scenarios for a look).
ShellRoot {
    id: root

    readonly property string outDir: Quickshell.env("GALLERY_OUT") ?? ""
    readonly property string only: Quickshell.env("GALLERY_ONLY") ?? ""
    readonly property bool hold: Quickshell.env("GALLERY_HOLD") === "1"
    readonly property string outputName: "GALLERY-1"

    readonly property var file: Fixture.parse(scenarioFile.text())
    readonly property var scenarios: file.scenarios ?? []
    // Named world fragments that scenarios `use` (merged in order, then
    // the scenario's own `world`)
    readonly property var sets: file.sets ?? {}
    // The settings file as the shell read it at start; scenarios merge theirs over it
    property var baseSettings: ({})
    property string appliedSettings: ""
    property string appliedOverrides: "{}"
    // The warnings the scenarios run so far expect (their `warns`)
    property var expectedWarnings: []

    // The scenario on screen and how it is drawn
    property var current: null
    property bool context: false
    property bool fullscreenWindow: false
    property bool dim: false
    property string lockView: ""
    property bool sideStrip: false

    // Walk state
    property var queue: []
    property int index: -1
    property var results: []
    property var pending: []
    property var onSettled: null
    property int settleWaited: 0
    property int typeTries: 0

    FileView {
        id: scenarioFile

        path: Quickshell.shellPath("gallery/scenarios.json")
        blockLoading: true
    }

    FileView {
        id: runFile

        printErrors: false
        path: root.outDir + "/run.json"
        blockWrites: true
    }

    FileView {
        id: expectedFile

        printErrors: false
        path: root.outDir + "/expected-warnings.txt"
        blockWrites: true
    }

    FileView {
        id: tokensFile

        printErrors: false
        path: root.outDir + "/tokens.json"
        blockWrites: true
    }

    Component.onCompleted: Qt.callLater(start)

    function start(): void {
        baseSettings = Settings.file;
        writeTokens();
        if (hold)
            return;
        const picks = only.split(",").filter(p => p !== "");
        queue = scenarios.filter(s => picks.length === 0 || picks.some(p => s.name === p || p.endsWith("/") && s.name.startsWith(p)));
        if (queue.length === 0) {
            console.error(`gallery: no scenario matches "${only}"`);
            Qt.quit();
            return;
        }
        console.info(`gallery: ${queue.length} scenarios`);
        next();
    }

    function next(): void {
        index++;
        if (index >= queue.length) {
            expectedFile.setText(expectedWarnings.map(w => w + "\n").join(""));
            runFile.setText(JSON.stringify({
                results: results
            }, null, 1));
            console.info("gallery: done");
            Qt.quit();
            return;
        }
        show(queue[index], () => grab(queue[index]));
    }

    // Puts a scenario on screen, then calls `done`
    function show(s: var, done: var): void {
        current = s;
        body.active = false;
        sideLoader.active = false;
        // The last scenario's `press`
        if (pressed) {
            pressed = false;
            pointer.mouseRelease(screen, -40, -40);
        }
        IslandState.close();
        IslandState.holdPeek(false);
        screen.x = 0;
        screen.y = 0;
        pointer.mouseMove(screen, -40, -40);

        // Both layers in place before one merge: the overrides merged over
        // the last scenario's settings could warn about what this one's fix
        const settings = JSON.stringify(Fixture.merge(baseSettings, s.settings ?? {}));
        const overrides = JSON.stringify(s.overrides ?? {});
        if (overrides !== appliedOverrides) {
            appliedOverrides = overrides;
            if (settings !== appliedSettings)
                Settings.readOverrides(overrides);
            else
                Settings.loadOverrides(overrides);
        }
        if (settings !== appliedSettings) {
            appliedSettings = settings;
            Settings.load(settings);
        }
        expectedWarnings = expectedWarnings.concat(s.warns ?? []);
        const world = (s.use ?? []).reduce((w, name) => {
            if (!(name in sets))
                console.error(`gallery: ${s.name}: no set named ${name}`);
            return Fixture.merge(w, sets[name] ?? {});
        }, {});
        Fixture.apply(Fixture.merge(world, s.world ?? {}));
        IslandState.output = outputName;

        context = s.context ?? false;
        fullscreenWindow = s.fullscreenWindow ?? false;
        dim = s.dim ?? false;
        lockView = s.lock ?? "";
        sideStrip = s.target === "side";
        body.active = true;
        sideLoader.active = sideStrip;

        // The side strip's window opens where the offscreen cursor is: the
        // pointer leaves it first, or its first dot shows as hovered. A lock
        // screen's caret is turned on right before the grab
        pending = (sideStrip ? [["unhover"]] : []).concat(s.steps ?? [], [["settle"]], s.late ?? [], lockView !== "" ? [["caret"]] : [], [["frames"]]);
        onSettled = done;
        stepTimer.interval = 80;
        stepTimer.restart();
    }

    // Runs the next step; each one says how long to wait before the one after it
    function step(): void {
        if (pending.length === 0) {
            const done = onSettled;
            onSettled = null;
            if (done)
                done();
            return;
        }
        const st = pending[0];
        pending = pending.slice(1);
        let wait = 30;
        try {
            wait = run(st);
        } catch (e) {
            console.error(`gallery: ${current.name}: step ${JSON.stringify(st)} failed: ${e}`);
        }
        if (wait < 0)
            return;
        stepTimer.interval = Math.max(1, wait);
        stepTimer.restart();
    }

    function view(name: string): var {
        const b = body.item;
        if (!b)
            return null;
        return name === "header" ? b.header : b.panels[name] ?? null;
    }

    function run(st: var): int {
        const op = st[0];
        if (op === "open") {
            IslandState.open(st[1], false);
            return 30;
        }
        if (op === "peek") {
            const make = Fixture.peekData[st[1]];
            IslandState.peek(st[1], make ? make(st[2] ?? {}) : st[2] ?? {}, 0, -1);
            return 30;
        }
        if (op === "call") {
            const v = view(st[1]);
            v[st[2]](...st.slice(3));
            return 30;
        }
        if (op === "callWith") {
            const v = view(st[1]);
            v[st[2]](v[st[3]][st[4]]);
            return 30;
        }
        if (op === "set") {
            view(st[1])[st[2]] = st[3];
            return 30;
        }
        if (op === "type") {
            const field = find(screen, it => it instanceof TextInput && it.activeFocus);
            // A field focused while its view was still faded out gets the
            // focus once the view shows
            if (!field && typeTries < 20) {
                typeTries++;
                pending = [st].concat(pending);
                return 50;
            }
            typeTries = 0;
            if (!field)
                throw new Error("no focused text field");
            field.text = st[1];
            field.cursorPosition = field.length;
            return 30;
        }
        if (op === "scroll") {
            const list = find(view(st[1]), it => it instanceof Flickable && it.visible && it.contentHeight > it.height);
            if (!list)
                throw new Error("nothing to scroll");
            const end = list.contentHeight - list.height;
            list.contentY = st[2] === "end" ? end : Math.min(end, st[2]);
            return 30;
        }
        if (op === "hover") {
            const spec = st[1];
            const target = match(spec);
            if (!target)
                throw new Error("nothing to hover");
            const at = spec.at ?? [0.5, 0.5];
            // The pointer only reaches what is inside the window: move the
            // screen so the target sits in the window's middle
            const p = target.mapToItem(null, target.width * at[0], target.height * at[1]);
            if (searchTop() === screen && (p.x < 0 || p.y < 0 || p.x >= win.width || p.y >= win.height)) {
                screen.x += win.width / 2 - p.x;
                screen.y += win.height / 2 - p.y;
            }
            hoverAt = at;
            hoverMoves = spec.moves ?? 1;
            hoverTarget = target;
            return hoverMoves > 1 ? 50 + hoverMoves * nudgeTimer.interval : 50;
        }
        if (op === "press") {
            const spec = st[1];
            const target = match(spec);
            if (!target)
                throw new Error("nothing to press");
            const at = spec.at ?? [0.5, 0.5];
            pointer.mousePress(target, target.width * at[0], target.height * at[1]);
            pressed = true;
            // The pressed fill shows at once; a hover fill still fading in
            // ends within this
            return Math.max(50, 2 * Theme.hoverIn);
        }
        if (op === "key") {
            const key = Qt["Key_" + st[1]] ?? (st[1].length === 1 ? st[1] : undefined);
            if (key === undefined)
                throw new Error(`no key ${st[1]}`);
            const mods = (st[2] ?? []).reduce((m, name) => {
                if (!(name in modifierKeys))
                    throw new Error(`no modifier ${name}`);
                return m | modifierKeys[name];
            }, Qt.NoModifier);
            pointer.keyClick(key, mods);
            return 30;
        }
        if (op === "ring") {
            const ring = find(screen, it => it.lit !== undefined && it.angle !== undefined);
            if (!ring)
                throw new Error("no lock ring");
            ring.angle = st[1].angle;
            ring.lit = st[1].lit;
            return 30;
        }
        // Internal, last before a lock screen's grab: the field's blinking
        // caret on
        if (op === "caret") {
            const field = find(screen, it => typeof it.restartBlink === "function");
            if (field)
                field.restartBlink();
            return 0;
        }
        if (op === "unhover") {
            pointer.mouseMove(sideLoader.item.contentItem, -40, -40);
            return 30;
        }
        if (op === "settle") {
            settleWaited = 0;
            settleTimer.restart();
            return -1;
        }
        if (op === "frames")
            return 50;
        if (op === "wait")
            return st[1];
        throw new Error("unknown step");
    }

    // Set by a hover step; the move happens a frame later, once the screen
    // has moved
    property var hoverTarget: null
    property var hoverAt: [0.5, 0.5]
    property int hoverMoves: 1
    onHoverTargetChanged: if (hoverTarget)
        Qt.callLater(() => {
            const x = hoverTarget.width * hoverAt[0];
            const y = hoverTarget.height * hoverAt[1];
            pointer.mouseMove(hoverTarget, x, y);
            if (hoverMoves > 1) {
                nudgeTimer.item = hoverTarget;
                nudgeTimer.at = Qt.point(x, y);
                nudgeTimer.left = hoverMoves - 1;
                nudgeTimer.restart();
            }
            hoverTarget = null;
        })

    // A hover's further moves (`moves`), each 1 px right of the last
    Timer {
        id: nudgeTimer

        property var item: null
        property point at
        property int left: 0

        interval: 30
        onTriggered: {
            nudgeTimer.at = Qt.point(nudgeTimer.at.x + 1, nudgeTimer.at.y);
            pointer.mouseMove(nudgeTimer.item, nudgeTimer.at.x, nudgeTimer.at.y);
            if (--nudgeTimer.left > 0)
                nudgeTimer.restart();
        }
    }

    // A press step's button is down
    property bool pressed: false
    readonly property var modifierKeys: ({
            shift: Qt.ShiftModifier,
            ctrl: Qt.ControlModifier,
            alt: Qt.AltModifier,
            meta: Qt.MetaModifier
        })

    // Where a hover or press looks: the side strip is a window of its own
    function searchTop(): var {
        return sideStrip && sideLoader.item ? sideLoader.item.contentItem : screen;
    }

    // The item a hover or press spec names (see the step list at the top)
    function match(spec: var): var {
        const top = spec.in ? match(spec.in) : searchTop();
        if (!top)
            return null;
        const valueAt = it => spec.prop.split(".").reduce((v, key) => v === null || v === undefined ? undefined : v[key], it);
        const pred = it => (spec.text !== undefined ? it.text === spec.text && it instanceof Text : valueAt(it) === spec.value) && reachable(it);
        if (spec.nth === undefined)
            return find(top, pred);
        const hits = findAll(top, pred).map(it => ({
                    item: it,
                    p: it.mapToItem(null, 0, 0)
                }));
        hits.sort((a, b) => a.p.y - b.p.y || a.p.x - b.p.x);
        return hits[spec.nth]?.item ?? null;
    }

    // An item the pointer can reach: some size, and nothing up to the
    // screen faded out (a row's actions fold to no width and opacity 0, the
    // buttons inside keep theirs)
    function reachable(it: var): bool {
        if (it.width <= 0 || it.height <= 0)
            return false;
        for (let p = it; p && p !== screen; p = p.parent) {
            if (p.opacity === 0)
                return false;
        }
        return true;
    }

    // Every match, depth first, visible items only; none inside a match (a
    // delegate and the row inside it often both carry the row's modelData)
    function findAll(top: var, pred: var): var {
        if (!top || !top.visible)
            return [];
        if (pred(top))
            return [top];
        let hits = [];
        for (const c of top.children)
            hits = hits.concat(findAll(c, pred));
        return hits;
    }

    // Depth first, visible items only
    function find(top: var, pred: var): var {
        if (!top || !top.visible)
            return null;
        if (pred(top))
            return top;
        for (const c of top.children) {
            const hit = find(c, pred);
            if (hit)
                return hit;
        }
        return null;
    }

    function loadingImages(top: var): int {
        let n = 0;
        const walk = it => {
            if (!it.visible)
                return;
            if (it instanceof Image && it.status === Image.Loading)
                n++;
            for (const c of it.children)
                walk(c);
        };
        walk(top);
        return n;
    }

    function grabItem(s: var): var {
        if (s.target === "screen")
            return screen;
        if (s.target === "side") {
            const w = sideLoader.item;
            return w ? find(w.contentItem, it => it instanceof Rectangle) : null;
        }
        return islandStage;
    }

    function fileOf(s: var): string {
        return s.name.replace(/\//g, "__") + ".png";
    }

    function grab(s: var): void {
        // A focused field's caret blinks: show it now, the grab is a frame away
        const field = find(screen, it => it instanceof TextInput && it.activeFocus);
        if (field) {
            field.cursorVisible = false;
            field.cursorVisible = true;
        }
        const item = grabItem(s);
        const record = {
            name: s.name,
            desc: s.desc ?? "",
            target: s.target ?? "island",
            file: fileOf(s),
            ok: false
        };
        if (!item) {
            console.error(`gallery: ${s.name}: nothing to grab`);
            results = results.concat([record]);
            Qt.callLater(next);
            return;
        }
        const ok = item.grabToImage(r => {
            record.ok = r.saveToFile(outDir + "/raw/" + record.file);
            if (!record.ok)
                console.error(`gallery: ${s.name}: saving the grab failed`);
            results = results.concat([record]);
            Qt.callLater(next);
        });
        if (!ok) {
            console.error(`gallery: ${s.name}: grabToImage refused`);
            results = results.concat([record]);
            Qt.callLater(next);
        }
    }

    // Theme, palette, fonts as rendered, and the settings that shape the
    // layout, for tokens.md
    function writeTokens(): void {
        const theme = {};
        for (const k in Theme) {
            const v = Theme[k];
            if (typeof v === "function" || k === "objectName" || k === "reloadableId" || k === "children")
                continue;
            // Colours print as #rrggbb, the colour tables as JSON
            theme[k] = typeof v !== "object" ? v : String(v).startsWith("[object") ? JSON.stringify(v) : String(v);
        }
        tokensFile.setText(JSON.stringify({
            theme: theme,
            palette: Settings.palette,
            fonts: Settings.fonts,
            resolvedFonts: {
                mono: monoProbe.fontInfo.family,
                ui: uiProbe.fontInfo.family
            },
            settings: Settings.values,
            defaults: Settings.defaults,
            dockSections: Settings.dockSections,
            // Each module's <name>.enable
            moduleEnables: Array.from(Modules.all).map(m => m.enableKey),
            screen: {
                width: screen.width,
                height: screen.height,
                scale: win.devicePixelRatio
            }
        }, null, 1));
    }

    Timer {
        id: stepTimer

        onTriggered: root.step()
    }

    // Twice the longest of the island's motions (island.motion and
    // island.speed applied: the open morph, content coming in, a list
    // settling), then until no image loads (at most 3 s more)
    readonly property int settleTime: 2 * Math.max(Theme.morphOpen, Theme.contentDelay + Math.max(Theme.fadeInDuration, Theme.contentMove), Theme.resizeDuration, Theme.dockFadeOut, Theme.quickDuration) + 40

    Timer {
        id: settleTimer

        interval: root.settleTime
        onTriggered: {
            if (root.loadingImages(screen) > 0 && root.settleWaited < 3000) {
                root.settleWaited += 100;
                interval = 100;
                restart();
                return;
            }
            interval = root.settleTime;
            stepTimer.interval = 30;
            stepTimer.restart();
        }
    }

    FloatingWindow {
        id: win

        implicitWidth: 1600
        implicitHeight: 1000
        color: Settings.palette.background
        title: "myelin gallery"

        TestCase {
            id: pointer

            name: "gallery"
            when: false
        }

        Text {
            id: monoProbe

            visible: false
            text: "x"
            font.family: Theme.monoFont
        }

        Text {
            id: uiProbe

            visible: false
            text: "x"
            font.family: Theme.font
        }

        // The screen of the scenarios; moves only to bring a hover target
        // into the window
        Item {
            id: screen

            width: Fixture.world.screen?.width ?? 1920
            height: Fixture.world.screen?.height ?? 1080

            // The island's sizes that follow its output (Island.qml binds the
            // same from its screen)
            Binding {
                target: Theme
                property: "outputWidth"
                value: screen.width
            }
            Binding {
                target: Theme
                property: "outputHeight"
                value: screen.height
            }

            // Context: the wallpaper and a window under the island
            Item {
                anchors.fill: parent
                visible: root.context

                Rectangle {
                    anchors.fill: parent
                    color: Settings.wallpaper.color
                }

                Image {
                    anchors.fill: parent
                    source: Bus.wallpaperFor(root.outputName)
                    fillMode: Image.PreserveAspectCrop
                    sourceSize.width: width
                    sourceSize.height: height
                    asynchronous: true
                }

                // A terminal-like window in niri's gaps, wide enough to
                // reach under the island's left half (its text shows
                // through the island's alpha), or fullscreen
                Rectangle {
                    x: root.fullscreenWindow ? 0 : 16
                    y: root.fullscreenWindow ? 0 : 16
                    width: root.fullscreenWindow ? parent.width : Math.round(parent.width * 0.6)
                    height: parent.height - 2 * y
                    radius: root.fullscreenWindow ? 0 : 12
                    color: "#16171f"
                    border.width: root.fullscreenWindow ? 0 : 2
                    border.color: Settings.palette.accent

                    Column {
                        x: 28
                        y: 22
                        spacing: 6

                        Repeater {
                            model: Fixture.world.window?.lines ?? []

                            Label {
                                required property string modelData

                                text: modelData
                                color: Settings.palette.text
                                font.pixelSize: 15
                            }
                        }
                    }
                }
            }

            // The island's layer surface: the screen's width at its top
            Item {
                id: islandStage

                width: parent.width
                height: Theme.surfaceHeight

                Loader {
                    id: body

                    anchors.horizontalCenter: parent.horizontalCenter
                    active: false
                    focus: true

                    sourceComponent: IslandBody {
                        output: root.outputName
                    }
                }
            }

            // The island's hit area on the stage, as Island.qml sets it
            Binding {
                target: IslandState
                property: "hitRect"
                when: body.item !== null
                value: body.item ? Qt.rect(Math.floor((islandStage.width - body.item.hitWidth) / 2), 0, body.item.hitWidth, body.item.hitHeight) : Qt.rect(0, 0, 0, 0)
            }

            // The idle dim at its end (lock/DimWindow.qml fades to it),
            // leaving out the island's hit area while the countdown peeks
            // (as IdleCountdown does)
            DimShade {
                anchors.fill: parent
                visible: root.dim
                opacity: Settings.idle.dimOpacity
                hole: IslandState.mode === "peek" && IslandState.peekKind === "idle" ? IslandState.hitRect : Qt.rect(0, 0, 0, 0)
            }

            Loader {
                anchors.fill: parent
                active: root.lockView !== ""

                sourceComponent: LockContent {
                    output: root.outputName
                    main: root.lockView === "main"
                }
            }
        }
    }

    // The side monitors' strip, a window of its own
    Loader {
        id: sideLoader

        active: false

        sourceComponent: SideStrip {
            screen: Quickshell.screens[0] ?? null
            output: root.outputName
        }
    }

    // For a look at one scenario with GALLERY_HOLD=1:
    // myelin ipc -p <gallery config> --any-display call gallery show sound/apps-many
    IpcHandler {
        target: "gallery"

        function show(name: string): string {
            const s = root.scenarios.find(x => x.name === name);
            if (!s)
                return "unknown scenario";
            root.show(s, null);
            return "ok";
        }
        function list(): string {
            return root.scenarios.map(s => s.name).join("\n");
        }
    }
}
