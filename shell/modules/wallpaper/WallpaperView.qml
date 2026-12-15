pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets

import qs.controls
import qs.island
import qs.lib
import qs.patterns
import qs.services
import qs.theme
import qs.widgets

// Wallpaper picker: a strip over the images of wallpaper.folder, the
// selected one large in the middle with the accent border, its neighbours
// smaller and dimmed at its sides, every frame in the shape of the screen
// it is for (a tall screen's are the landscape ones turned, the long side
// as wide as a landscape frame; smaller still where that doesn't fit the
// panel's maximum height); under it the file name (elided in the middle, so
// the extension stays) and "n / total". With wallpaper.perScreen and more
// than one monitor, a screen control above the strip picks which one it is
// for: "All screens", then each monitor (Wallpapers.screens); it starts on
// "All screens" (wallpaper.openOn "island": on the island's monitor). Opens
// on the image the screen shows. Left/Right, Up/Down and the wheel move by
// one, PageUp/PageDown by 5, Home/End to the ends, a click on another frame
// moves there; moving stops at the ends and slides the strip. Tab/Shift+Tab
// (or a click on the control) go to the next/previous screen, round from the
// last to the first: the selection goes to that screen's image. F1 or "?"
// shows the keys (KeyHelp, from `keyList`); any key closes it.
//
// What a move does, by wallpaper.confirm:
// - false: the selected image is set after a short pause (one set per pause,
//   not per key while a key repeats), on "All screens" for every monitor
//   (their own picks dropped). Enter (or a click on the middle) closes the
//   island; Esc and every other close just close. A set still waiting for
//   its pause is made before the picker closes or goes to another screen.
// - true: with wallpaper.preview the desktop shows the selected image after
//   the pause (on every monitor for "All screens"); Enter (or a click on the
//   middle) keeps it and closes ("All screens" sets every monitor and drops
//   their own picks); Esc, and closing without Enter (a click outside,
//   auto-close, another state), puts back the image before. Going to
//   another screen ends the preview.
//
// Thumbnails load only for the frames within `near` of the selection; the
// others are plain tiles until they come near.
//
// No text field: the keys go to the view, which takes the focus inside the
// island's focus scope while it is active (it stays visible while the key
// help hides the strip; the screen control never takes the focus, so the
// arrows stay the strip's). The pinned island has the keyboard already, so
// the view doesn't ask for it (wantsKeyboard would also stop the
// auto-close).
PanelView {
    id: root

    readonly property var config: Settings.wallpaper
    readonly property var items: Wallpapers.items
    property int selected: 0
    // The selected image's path, so a change in the folder keeps the selection on it
    property string selectedPath: ""
    // Where the strip stands, in frames (the selection, or on its way there)
    property real position: 0
    // The key help shows in place of the strip
    property alias helpOpen: help.open

    // The output the picker sets; "": every output ("All screens", or
    // perScreen off)
    property string target: ""
    // Without wallpaper.confirm: the move waiting for its pause, { path,
    // target }, else null; and the last one set while open, which the
    // selection on another screen follows while Wallpapers still checks it
    property var pending: null
    property var lastSet: null
    // The screen control: with perScreen and more than one monitor; its
    // targets in order
    readonly property bool screenControl: config.perScreen && Wallpapers.screens.length > 1
    readonly property var targets: [""].concat(Wallpapers.screens.map(s => s.name))
    // Width over height of the target's screen (every screen: the island's)
    readonly property real aspect: (Wallpapers.screens.find(s => s.name === (target !== "" ? target : IslandState.output)) ?? Wallpapers.screens[0])?.aspect ?? 16 / 9

    // Height for the middle frame: the panel's maximum less the footer, the
    // screen control and the gaps
    readonly property real frameRoom: Theme.panelMaxHeight - 2 * padding - footer.implicitHeight - spacing - 2 * Theme.gapSmall - (screenControl ? screenPicker.implicitHeight + spacing : 0)
    // The frames at their sizes; a tall screen's turned (the middle one's
    // height the landscape width), smaller still (the shape kept) where the
    // middle frame would not fit the room
    readonly property real frameScale: Math.min(1, aspect, frameRoom * aspect / Theme.wallpaperFrameWidth)
    // Frame sizes: the middle one and the others; one decode size for all, at
    // twice the middle frame's, so moving finds them in Qt's cache
    readonly property int frameWidth: Math.round(Theme.wallpaperFrameWidth * frameScale)
    readonly property int frameHeight: Math.min(Math.round(frameWidth / aspect), Math.floor(frameRoom))
    readonly property int sideWidth: Math.round(Theme.wallpaperSideWidth * frameScale)
    // From the middle frame's centre to a neighbour's, and between two
    // neighbours further out
    readonly property real firstStep: (frameWidth + sideWidth) / 2 + Theme.wallpaperGap
    readonly property real step: sideWidth + Theme.wallpaperGap
    // Thumbnails load this many frames either side of the selection
    readonly property int near: 3

    // The keys and what they do; the key help lists them. Read with press()
    // below, which it describes.
    readonly property var keyList: (screenControl ? [
            {
                keys: "Tab · Shift+Tab",
                text: "Next screen, previous screen"
            }
        ] : []).concat([
        {
            keys: "← → ↑ ↓ · wheel",
            text: config.confirm ? "Move by one" : screenControl ? "Move by one and set it (All screens: every monitor)" : "Move by one and set it"
        },
        {
            keys: "PgUp · PgDn",
            text: "Move by 5"
        },
        {
            keys: "Home · End",
            text: "First, last"
        },
        {
            keys: "Enter",
            text: config.confirm ? "Keep it and close" : "Close"
        },
        {
            keys: "click",
            text: config.confirm ? "Move to an image; on the middle one: keep it" : "Move to an image; on the middle one: close"
        },
        {
            keys: "Esc",
            text: config.confirm ? "Put back the one before and close" : "Close"
        }
    ])

    function select(i: int): void {
        if (items.length === 0)
            return;
        // A key past an end changes nothing, so it sets nothing either (on
        // "All screens" a set would drop every monitor's own pick)
        const next = Math.max(0, Math.min(items.length - 1, i));
        if (next === selected && items[next].path === selectedPath)
            return;
        selected = next;
        selectedPath = items[selected].path;
        slide.stop();
        slide.to = selected;
        slide.start();
        if (!config.confirm)
            pending = {
                path: selectedPath,
                target: target
            };
        pause.restart();
    }

    // By `delta`, stopping at the ends
    function move(delta: int): void {
        select(selected + delta);
    }

    // The selection on `path` (else the first image), the strip there at
    // once; a waiting set of another image is dropped (one the folder lost)
    function jumpTo(path: string): void {
        slide.stop();
        const i = items.findIndex(it => it.path === path);
        selected = Math.max(0, i);
        selectedPath = items.length > 0 ? items[selected].path : "";
        position = selected;
        if (pending !== null && pending.path !== selectedPath)
            pending = null;
    }

    // Sets `path` for `output`: "All screens" (perScreen, "") sets every
    // monitor and drops their own picks
    function put(path: string, output: string): void {
        if (config.perScreen && output === "")
            Wallpapers.setAll(path);
        else
            Wallpapers.set(path, output);
        lastSet = {
            path: path,
            target: output
        };
    }

    // Makes the set waiting for its pause now
    function flush(): void {
        const p = pending;
        pending = null;
        if (p !== null)
            put(p.path, p.target);
    }

    // What `name` shows: the last image set from here while Wallpapers is
    // still checking it (its probe waits), else its pick
    function shownOn(name: string): string {
        const s = lastSet;
        if (s !== null && (s.target === name || config.perScreen && s.target === "") && Wallpapers.probes.some(pr => pr.file === Wallpapers.expand(s.path)))
            return s.path;
        return Wallpapers.pathFor(name);
    }

    // The picker for `name` ("": every screen): a waiting set is made for
    // the screen it was for, the preview ends, the selection goes to what
    // the new one shows
    function chooseScreen(name: string): void {
        pause.stop();
        flush();
        Wallpapers.stopPreview();
        target = name;
        jumpTo(shownOn(name));
    }

    // Enter: with wallpaper.confirm keeps the selected image, else makes a
    // waiting set (never one without a move: the picker opens on "All
    // screens", and closing it with Enter must not drop every monitor's own
    // pick); then closes
    function pick(): void {
        const it = items[selected];
        if (!it)
            return;
        pause.stop();
        if (config.confirm) {
            // The held preview becomes the picked image, so the desktop
            // doesn't flash back to the old one while the pick is checked
            // and saved
            if (config.preview)
                Wallpapers.preview(it.path, target);
            put(it.path, target);
        } else {
            flush();
        }
        IslandState.close();
    }

    // The view's keys; Escape, Ctrl+Tab (the next panel) and anything else
    // go on to the island
    function press(event: var): bool {
        if (help.keys(event, true))
            return true;
        const tab = event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab;
        if (tab && !(event.modifiers & Qt.ControlModifier)) {
            if (!screenControl)
                return false;
            const n = targets.length;
            const d = event.key === Qt.Key_Backtab || event.modifiers & Qt.ShiftModifier ? -1 : 1;
            chooseScreen(targets[((targets.indexOf(target) + d) % n + n) % n]);
            return true;
        }
        const back = event.key === Qt.Key_Left || event.key === Qt.Key_Up;
        const fwd = event.key === Qt.Key_Right || event.key === Qt.Key_Down;
        if (back || fwd)
            move(back ? -1 : 1);
        else if (event.key === Qt.Key_PageUp || event.key === Qt.Key_PageDown)
            move(event.key === Qt.Key_PageUp ? -5 : 5);
        else if (event.key === Qt.Key_Home)
            select(0);
        else if (event.key === Qt.Key_End)
            select(items.length - 1);
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
            pick();
        else
            return false;
        return true;
    }

    // Up: the previous image, down: the next (WheelSteps)
    function scrolled(event: var): void {
        const step = wheelSteps.step(event);
        if (step !== 0)
            move(step);
    }

    // The centre of a frame `t` frames from the middle, from the strip's
    // centre: the neighbours sit next to the middle frame, the others a
    // neighbour's width apart
    function offsetAt(t: real): real {
        const a = Math.abs(t);
        return Math.sign(t) * (a <= 1 ? a * firstStep : firstStep + (a - 1) * step);
    }

    // Every way the view closes makes a waiting set and ends a preview: Esc,
    // Enter (the pick shows once it loaded), a click outside, the
    // auto-close, another state
    onActiveChanged: {
        if (active) {
            help.open = false;
            wheelSteps.sum = 0;
            pending = null;
            lastSet = null;
            // With the control "All screens" (openOn "island": the island's
            // screen, "All screens" when the control doesn't list it);
            // without it the island's screen
            target = config.perScreen && (!screenControl || config.openOn === "island" && targets.includes(IslandState.output)) ? IslandState.output : "";
            jumpTo(Wallpapers.pathFor(target));
            forceActiveFocus();
        } else {
            pause.stop();
            flush();
            Wallpapers.stopPreview();
        }
    }

    Keys.onPressed: event => {
        event.accepted = root.press(event);
    }

    // Files added or removed: the selection stays on its image if it is still there
    onItemsChanged: {
        if (items.length === 0)
            return;
        const i = items.findIndex(it => it.path === selectedPath);
        jumpTo(items[i >= 0 ? i : Math.min(selected, items.length - 1)].path);
    }

    // The set (wallpaper.confirm: the preview) follows the selection after a
    // pause, not every key press
    Timer {
        id: pause

        interval: 150
        onTriggered: {
            if (!root.config.confirm) {
                root.flush();
                return;
            }
            const it = root.items[root.selected];
            if (root.active && root.config.preview && it)
                Wallpapers.preview(it.path, root.target);
        }
    }

    // No gap after a step: every notch moves
    WheelSteps {
        id: wheelSteps

        interval: 0
    }

    NumberAnimation {
        id: slide

        target: root
        property: "position"
        duration: Theme.contentMove
        easing.type: Theme.morphEasing
    }

    component Frame: ClippingRectangle {
        id: frame

        required property int index
        readonly property var image: root.items[index] ?? null
        // Frames from the middle (fractional while the strip slides), and
        // how far it is from being the middle one (0) to a neighbour (1)
        readonly property real t: index - root.position
        readonly property real side: Math.min(1, Math.abs(t))
        // Past the neighbours a frame fades out (gone two frames away), so
        // none shows cut at the strip's edges
        readonly property bool middle: index === root.selected

        x: (strip.width - width) / 2 + root.offsetAt(t)
        y: (strip.height - height) / 2
        width: root.frameWidth + (root.sideWidth - root.frameWidth) * side
        height: Math.round(width / root.aspect)
        visible: Math.abs(t) < 2
        opacity: (1 + (Theme.wallpaperSideOpacity - 1) * side) * Math.min(1, 2 - Math.abs(t))
        radius: Theme.pictureRadius
        color: Theme.hover
        border.width: middle ? Theme.selectedBorder : 1
        border.color: middle ? Theme.accentInk : Theme.fillBorder

        Image {
            anchors.fill: parent
            visible: status === Image.Ready
            // Only near the selection: a plain tile until it comes near
            source: frame.image && Math.abs(frame.index - root.selected) <= root.near ? Wallpapers.url(frame.image.path) : ""
            sourceSize: Qt.size(2 * root.frameWidth, 2 * root.frameHeight)
            asynchronous: true
            fillMode: Image.PreserveAspectCrop
        }

        TapHandler {
            onTapped: frame.middle ? root.pick() : root.select(frame.index)
        }
    }

    Segmented {
        id: screenPicker

        Layout.alignment: Qt.AlignHCenter
        visible: root.screenControl && !root.helpOpen
        model: [
            {
                label: "All screens"
            }
        ].concat(Wallpapers.screens.map(s => ({
                    label: s.label,
                    icon: Icons.monitor
                })))
        current: root.targets.indexOf(root.target)
        onPicked: index => root.chooseScreen(root.targets[index])
    }

    Item {
        id: strip

        Layout.fillWidth: true
        Layout.preferredHeight: root.frameHeight + 2 * Theme.gapSmall
        visible: root.items.length > 0 && !root.helpOpen
        clip: true

        Repeater {
            model: root.items.length

            Frame {}
        }

        WheelHandler {
            target: null
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => root.scrolled(event)
        }
    }

    RowLayout {
        id: footer

        Layout.fillWidth: true
        Layout.leftMargin: Theme.gap
        Layout.rightMargin: Theme.gap
        visible: root.items.length > 0 && !root.helpOpen
        spacing: Theme.gapMedium

        Label {
            Layout.fillWidth: true
            elide: Text.ElideMiddle
            textFormat: Text.PlainText
            text: root.items[root.selected]?.name ?? ""
        }

        Label {
            color: Theme.inkMuted
            font.pixelSize: Theme.smallFontSize
            tabular: true
            text: `${root.selected + 1} / ${root.items.length}`
        }
    }

    KeyHelp {
        id: help

        rows: root.keyList
    }

    EmptyState {
        visible: root.items.length === 0 && !root.helpOpen
        text: Wallpapers.dirExists ? `No images in ${root.config.folder}` : `Folder not found: ${root.config.folder}`
        reason: Wallpapers.dirExists ? "jpg, png, webp, avif or jxl" : "wallpaper.folder in settings"
    }
}
