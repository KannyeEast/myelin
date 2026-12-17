pragma Singleton

import QtQuick
import Quickshell

import qs.registry
import qs.services
import qs.theme

// What the island shows. IPC, hover and events only go through here.
//
// A state is either pinned (opened on purpose: keybind/IPC, a dock click, a
// peek click) or hover-opened (the bar, shown while the pointer is over the
// notch, island.hover).
// A pinned state takes the keyboard, closes on Escape and on a click outside,
// and closes on its own a while after the pointer left it (Island.qml). A
// hover-opened bar closes shortly after the pointer leaves. A peek is neither:
// a compact view of one event that closes after a few seconds (a notification
// without a timeout, e.g. a critical one, stays until clicked or dismissed,
// a peek source's request until answered).
// Which event peeks, and when, is Peeks.qml's choice; this only shows it.
Singleton {
    id: root

    // Known modes (shell/registry/Views.qml); each has a view in IslandBody.
    // "peek" opens only through peek().
    readonly property var modes: Views.modes

    property string mode: "rest"
    readonly property bool expanded: mode !== "rest"

    // How the island moves into the mode it shows (IslandBody's shape and
    // the views read it): "open" to a higher state (rest < peek < bar <
    // panel), "close" to a lower one, "switch" from panel to panel, "peek"
    // for a peek coming in over the notch or changing its size, "swap" for a
    // peek of the same size taking another's place (the shape stays, the
    // content cross-fades), and "resize" once the morph is over (the shape
    // following its content: a list filtering, a tray icon coming). Only
    // go() writes it, and always before the mode: a Behavior reads its
    // duration when its target moves, so the kind must be in place by then.
    property string motion: "resize"
    // A panel switch: 1 when the new panel's dock icon is right of the old
    // one's, -1 left of it; 0 for anything else or a panel without an icon
    property int motionDir: 0

    // The dock's icons as it shows them: the sections of dock.sections
    // without the states that are off or not docked, empty ones dropped; and
    // all of them in one row, left to right (a panel switch slides, Ctrl+Tab
    // and the dock's scroll step in this order)
    readonly property var dockSections: Settings.dockSections.map(s => s.items.filter(m => root.enabled(m) && root.docked(m))).filter(items => items.length > 0)
    readonly property var dockOrder: dockSections.reduce((all, items) => all.concat(items), [])

    // Opened on purpose; see above
    property bool pinned: false
    readonly property bool hoverOpened: expanded && mode !== "peek" && !pinned

    // What the peek shows: a kind of the registry (registry/PeekKinds.qml:
    // the core's and the modules' level, status and wide kinds)
    // with its event's data
    property string peekKind: ""
    property var peekData: ({})
    // The level peeks (the registry's level kinds: a repeat key updates one
    // in place) and the wide ones (two lines: the registry's wide kinds); a
    // peek of the same width as the one showing swaps its content in place,
    // another one morphs the shape
    readonly property var levelPeeks: PeekKinds.all.filter(p => p.shape === "level").map(p => p.kind)
    readonly property var widePeeks: PeekKinds.all.filter(p => p.shape === "wide").map(p => p.kind)
    // Which of IslandBody's two peek views shows the peek (0 or 1): a peek
    // taking another's place goes to the other one, so the old content
    // fades out while the new one comes in
    property int peekSlot: 0
    // ms the current peek shows (its full time); 0 = until clicked or
    // dismissed
    property int peekDuration: 0
    // When its time last started (Date.now()), for the time it has left
    property real peekStartedAt: 0
    // A peek pushed aside comes back with at least this many ms (or its whole
    // time, if shorter)
    readonly property int peekMinRemaining: 1000

    // A peek ended: its kind and data, why, and the ms it had left. Reasons:
    // "timeout", "clicked" (its action ran, or a click opened its state:
    // openPeekTarget), "dismissed" (right-click, close, Escape, the IPC's
    // dismissPeek), "replaced" (another peek took its place) or "opened" (a
    // state opened over it: open, toggle, IPC, a peek source). Left:
    // what its timer had to run, the whole time while the pointer held it,
    // 0 for one without a time.
    // Sent before the mode changes, from endPeek() only.
    signal peekEnded(kind: string, data: var, reason: string, remaining: int)

    // The pointer is on the island (Island sets it through holdPeek()): a
    // peek under it waits, also when a new event comes in meanwhile
    property bool peekHeld: false

    // How many items, from the first, the bar's part that folds (the tray
    // module's) draws; that part's list (the tray module's TrayView) shows
    // the rest. BarView sets it from the part's `count`; 0 while no zone
    // holds that part (or its module is off): the list then shows them all.
    property int barFoldCount: 0

    // A tray item's menu is open: the island stays open under it (the tray
    // module's TrayItem and TrayView set it)
    property bool trayMenuOpen: false

    // The state a click on a peek opens (a notification's rules may name
    // another: the notifications module's clickTarget), by kind, from its
    // PeekSpec; "": none, the click ends the peek. Peek kinds are no views;
    // the core's targets are checked against the registry at start.
    readonly property var peekTargets: PeekKinds.all.reduce((targets, p) => {
        targets[p.kind] = p.opens;
        return targets;
    }, {})

    // The island's output name (shell.qml sets it)
    property string output: ""
    // Where the island takes input on its output, from the top-left corner
    // (Island sets it): the idle dim leaves it out while the countdown peeks
    property rect hitRect: Qt.rect(0, 0, 0, 0)
    // A fullscreen window (a video) covers the island's output (the peek
    // rules read it: peek.fullscreen)
    readonly property bool fullscreenWindow: output !== "" && Compositor.fullscreenOn(output)
    // ... and island.fullscreen.hide is on
    readonly property bool fullscreen: Settings.fullscreenHide && fullscreenWindow
    // At rest over that window: the notch is not drawn and takes no input, the
    // top edge opens nothing. Peeks and states opened on purpose still show;
    // once they close, the island is hidden again.
    readonly property bool hidden: fullscreen && mode === "rest"

    // A state that can open: rest, peek and the bar always; a view when its
    // registry entry's boolean setting (a module's <module>.enable) is true,
    // or always when the entry names no setting (a core view with `enable`
    // "")
    function enabled(m: string): bool {
        if (Views.fixed.includes(m))
            return true;
        const view = Views.byId(m);
        if (view === null)
            return false;
        return view.enable === "" || Settings.isOn(view.enable);
    }

    // The island (its IslandBody sets this; there is one, on the main
    // output): the panel views, by registry id, and whether the open panel
    // lends the keyboard (ClickCatcher). Qt sets it back to null
    // when that island is destroyed; a newer one (another main output) has
    // set itself by then or does so when it completes.
    property IslandBody body: null

    // A state that is on has its dock icon unless its view says otherwise
    // (PanelView.docked, e.g. media under dock.media "auto" while no player
    // exists). Only the icon: the state still opens by keybind or IPC.
    function docked(m: string): bool {
        return body?.panels[m]?.docked ?? true;
    }

    // The setting that turns a state on, for warnings
    function switchOf(m: string): string {
        return Views.byId(m)?.enable ?? "";
    }

    function open(m: string, byHover: bool): void {
        if (m === "peek") {
            console.warn("island: peek opens on events only, not by open()");
            return;
        }
        if (!modes.includes(m)) {
            console.warn("island: unknown mode", m);
            return;
        }
        if (!enabled(m)) {
            console.warn(`island: ${m} is off (${switchOf(m)})`);
            return;
        }
        if (m === "rest") {
            close();
            return;
        }
        endPeek("opened");
        go(m, false);
        pinned = !(byHover ?? false);
    }

    function close(): void {
        closeWith("dismissed");
    }

    // Closes with a reason for a peek that is showing (see peekEnded)
    function closeWith(reason: string): void {
        closeSerial++;
        endPeek(reason);
        go("rest", false);
        pinned = false;
    }

    // Counts closes: a click whose press began before a close (Escape while
    // the button is held) is dropped, so the island doesn't open again on
    // release. Escape wins over everything else.
    property int closeSerial: 0

    // Where a mode stands: rest 0, peek 1, bar 2, a panel 3
    function rank(m: string): int {
        return m === "rest" ? 0 : m === "peek" ? 1 : m === "bar" ? 2 : 3;
    }

    // The one place the mode changes: the kind of motion and its direction
    // first, then the mode. A peek replacing a peek counts as a peek motion
    // (its size may change), or with `swap` as a swap (same size); any other
    // mode that stays leaves the motion.
    function go(m: string, swap: bool): void {
        const from = mode;
        if (m === from && m !== "peek")
            return;
        const r = rank(m);
        const r0 = rank(from);
        motion = swap ? "swap" : r === 3 && r0 === 3 ? "switch" : r < r0 ? "close" : m === "peek" ? "peek" : "open";
        const a = dockOrder.indexOf(from);
        const b = dockOrder.indexOf(m);
        motionDir = motion === "switch" && a >= 0 && b >= 0 ? Math.sign(b - a) : 0;
        decay.interval = Theme.morph(motion);
        decay.restart();
        mode = m;
    }

    // The one place a peek ends: tells peekEnded, stops its timer
    function endPeek(reason: string): void {
        if (mode !== "peek")
            return;
        const left = peekLeft();
        peekTimer.stop();
        peekEnded(peekKind, peekData, reason, left);
    }

    // ms the peek showing has left (see peekEnded)
    function peekLeft(): int {
        if (peekDuration <= 0)
            return 0;
        if (!peekTimer.running)
            return peekDuration;
        const interval = peekTimer.interval;
        return Math.max(Math.min(peekMinRemaining, interval), interval - (Date.now() - peekStartedAt));
    }

    // Pin the bar open, or close whatever is pinned. A hover-opened bar or a
    // peek gets pinned as the bar.
    function toggle(): void {
        if (pinned)
            close();
        else
            open("bar", false);
    }

    // Open a panel, or go back to the bar if it is already open
    function togglePanel(m: string): void {
        open(mode === m ? "bar" : m, false);
    }

    // From a panel, the next (1) or previous (-1) one in the dock's order;
    // with `wrap` past the last comes the first (Ctrl+Tab), without it the
    // ends stay (the dock's scroll). A panel without a dock icon goes to the
    // first or the last. Nothing from rest, a peek or the bar.
    function stepPanel(delta: int, wrap: bool): void {
        const n = dockOrder.length;
        if (rank(mode) < 3 || n === 0)
            return;
        const i = dockOrder.indexOf(mode);
        const j = i < 0 ? (delta > 0 ? 0 : n - 1) : wrap ? (i + delta + n) % n : Math.max(0, Math.min(n - 1, i + delta));
        if (dockOrder[j] !== mode)
            open(dockOrder[j], false);
    }

    // Shows an event for a moment. Only over the rest notch or another peek,
    // never over something the user opened; a second peek ends the first one
    // and restarts the time. `duration` in ms, 0 = until clicked or
    // dismissed. `first` > 0: the first run of its time is that long instead
    // (a peek pushed aside coming back with what it had left); a repeat or
    // the pointer leaving gives it its full time again. Events come through
    // Peeks, which decides whether they may show.
    //
    // Over a peek: a repeat of the same level key updates it in place;
    // anything else goes to the other peek view (peekSlot), after the motion
    // is set, so the shape reads "swap" (same width: the content
    // cross-fades) or "peek" (the shape morphs) when the view changes.
    function peek(kind: string, data: var, duration: int, first: int): void {
        if (mode !== "rest" && mode !== "peek")
            return;
        if (!(kind in peekTargets)) {
            console.warn("island: unknown peek kind", kind);
            return;
        }
        endPeek("replaced");
        const from = mode === "peek" ? peekKind : "";
        const inPlace = from === kind && levelPeeks.includes(kind);
        const swap = from !== "" && !inPlace && widePeeks.includes(from) === widePeeks.includes(kind);
        go("peek", swap);
        if (from !== "" && !inPlace)
            peekSlot = 1 - peekSlot;
        peekKind = kind;
        peekData = data;
        peekDuration = Math.max(0, duration ?? 0);
        pinned = false;
        runPeekTimer(first > 0 ? first : peekDuration);
    }

    // New data for the peek showing, if it is of `kind` (the idle
    // countdown's next second): no motion, its full time again
    function updatePeek(kind: string, data: var): void {
        if (mode !== "peek" || peekKind !== kind)
            return;
        peekData = data;
        restartPeek();
    }

    // The current peek gets its full time again (a repeat of the same
    // notification); one without a time or under the pointer stays as it is
    function restartPeek(): void {
        if (mode === "peek")
            runPeekTimer(peekDuration);
    }

    // Starts the peek's timer for `ms` (not under the pointer, not for a
    // peek without a time)
    function runPeekTimer(ms: int): void {
        peekTimer.stop();
        if (!peekHeld && peekDuration > 0) {
            peekTimer.interval = ms;
            peekStartedAt = Date.now();
            peekTimer.start();
        }
    }

    // The pointer is on the peek: it stays until the pointer leaves, then gets
    // its full time again
    function holdPeek(held: bool): void {
        peekHeld = held;
        if (mode !== "peek")
            return;
        if (held)
            peekTimer.stop();
        else
            restartPeek();
    }

    // A click on the peek: `target` pinned, or with "" the full state behind
    // it (peekTargets). Not through open(): its "opened" would put a clicked
    // notification back in the queue to peek again. A target that is off
    // falls back to the peek's own state; with that off too, or without a
    // state behind it, the peek just ends.
    function openPeekTarget(target: string): void {
        if (mode !== "peek")
            return;
        const own = peekTargets[peekKind];
        let m = target || own;
        if (m !== "" && (!modes.includes(m) || m === "rest" || m === "peek" || !enabled(m))) {
            const fallback = enabled(own) ? own : "";
            // The peek's own state being off is the user's choice: no warning
            if (m !== own) {
                const off = modes.includes(m) && !enabled(m) ? `, it is off (${switchOf(m)})` : "";
                console.warn(`island: a peek click can't open ${m}${off} - ${fallback !== "" ? "opening " + fallback : "closing"}`);
            }
            m = fallback;
        }
        if (m === "") {
            closeWith("clicked");
            return;
        }
        endPeek("clicked");
        go(m, false);
        pinned = true;
    }

    // A core kind's peek target that is no view could never open. A
    // module's kind may open a panel of another module, which a build can
    // leave out: no warning, a click on its peek just ends it
    // (openPeekTarget).
    function checkPeekTargets(): void {
        const core = Array.from(PeekKinds.core).map(p => p.kind);
        for (const kind of Object.keys(peekTargets)) {
            if (PeekKinds.byKind(kind) !== null && !core.includes(kind))
                continue;
            if (peekTargets[kind] !== "" && !Views.ids.includes(peekTargets[kind]))
                console.warn(`island: the ${kind} peek opens ${peekTargets[kind]}, which is no view in shell/registry/Views.qml`);
        }
    }

    Component.onCompleted: Qt.callLater(checkPeekTargets)

    // A state turned off while it is open closes
    Connections {
        target: Settings

        function onValuesChanged(): void {
            if (!root.enabled(root.mode))
                root.close();
        }
    }

    // The morph is over: what changes size from now on follows its content
    Timer {
        id: decay

        onTriggered: root.motion = "resize"
    }

    Timer {
        id: peekTimer

        // A toggle or a click may have opened something else meanwhile
        onTriggered: if (root.mode === "peek")
            root.closeWith("timeout")
    }
}
