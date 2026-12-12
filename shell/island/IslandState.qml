pragma Singleton

import QtQuick
import Quickshell

import qs.registry
import qs.services

// What the island shows. IPC, hover and events only go through here.
//
// A state is either pinned (opened on purpose: keybind/IPC, a dock click, a
// peek click) or hover-opened (the bar, shown while the pointer is over the
// notch, island.hover).
// A pinned state takes the keyboard, closes on Escape and on a click outside,
// and closes on its own a while after the pointer left it (Island.qml). A
// hover-opened bar closes shortly after the pointer leaves. A peek is neither:
// a compact view of one event that closes after a few seconds (a notification
// without a timeout, e.g. a critical one, stays until clicked or dismissed).
Singleton {
    id: root

    // Known modes (shell/registry/Views.qml); each has a view in IslandBody.
    // "peek" opens only through peek().
    readonly property var modes: Views.modes

    property string mode: "rest"
    readonly property bool expanded: mode !== "rest"

    // Opened on purpose; see above
    property bool pinned: false
    readonly property bool hoverOpened: expanded && mode !== "peek" && !pinned

    // What the peek shows: "volume" { level, muted }, "brightness" { level }
    // (a brightness key), "keyboard" { level } (a keyboard light key),
    // "notification" { entry } (a NotificationEntry, live while it shows)
    property string peekKind: ""
    property var peekData: ({})
    // ms the current peek shows; 0 = until clicked or dismissed
    property int peekDuration: 0

    // A peek ended: its kind and data, and why: "timeout", "clicked" (its
    // action ran, or a click opened its state: openPeekTarget), "dismissed"
    // (right-click, close, Escape), "replaced" (another peek took its place)
    // or "opened" (a state opened over it: open, toggle, IPC, a pairing
    // request).
    // Sent before the mode changes, from endPeek() only.
    signal peekEnded(kind: string, data: var, reason: string)

    // The pointer is on the island (Island sets it through holdPeek()): a
    // peek under it waits, also when a new event comes in meanwhile
    property bool peekHeld: false

    // A tray item's menu is open: the island stays open under it (TrayItem sets it)
    property bool trayMenuOpen: false

    // The state a click on a peek opens (a notification's rules may name
    // another: Notifications.clickTarget). Peek kinds are no views; the
    // targets are checked against the registry at start.
    readonly property var peekTargets: ({
            volume: "sound",
            brightness: "sound",
            keyboard: "sound",
            notification: "notifications"
        })

    // The island's output name (shell.qml sets it)
    property string output: ""
    // A fullscreen window (a video) covers the island's output and
    // island.fullscreen.hide is on
    readonly property bool fullscreen: Settings.fullscreenHide && output !== "" && Compositor.fullscreenOn(output)
    // At rest over that window: the notch is not drawn and takes no input, the
    // top edge opens nothing. Peeks and states opened on purpose still show;
    // once they close, the island is hidden again.
    readonly property bool hidden: fullscreen && mode === "rest"

    // A state that can open: rest, peek and the bar always; a view when its
    // registry entry's setting turns it on (island.states lists it, or its
    // boolean setting, e.g. vpn.enable, is true)
    function enabled(m: string): bool {
        if (Views.fixed.includes(m))
            return true;
        const view = Views.byId(m);
        if (view === null)
            return false;
        return view.enable === "island.states" ? Settings.islandStates.includes(m) : Settings.valueAt(view.enable) === true;
    }

    // The setting that turns a state on, for warnings
    function switchOf(m: string): string {
        return Views.byId(m)?.enable ?? "island.states";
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
        mode = m;
        pinned = !(byHover ?? false);
    }

    function close(): void {
        closeWith("dismissed");
    }

    // Closes with a reason for a peek that is showing (see peekEnded)
    function closeWith(reason: string): void {
        endPeek(reason);
        mode = "rest";
        pinned = false;
    }

    // The one place a peek ends: tells peekEnded, stops its timer
    function endPeek(reason: string): void {
        if (mode !== "peek")
            return;
        peekTimer.stop();
        peekEnded(peekKind, peekData, reason);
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

    // Shows an event for a moment. Only over the rest notch or another peek,
    // never over something the user opened; a second peek ends the first one
    // and restarts the time. `duration` in ms, 0 = until clicked or
    // dismissed, -1 = island.peek.<kind>.
    function peek(kind: string, data: var, duration: int): void {
        if (mode !== "rest" && mode !== "peek")
            return;
        if (!(kind in peekTargets)) {
            console.warn("island: unknown peek kind", kind);
            return;
        }
        endPeek("replaced");
        peekKind = kind;
        peekData = data;
        peekDuration = (duration ?? -1) >= 0 ? duration : Settings.peekDurations[kind] ?? 0;
        mode = "peek";
        pinned = false;
        restartPeek();
    }

    // The current peek gets its full time again (a repeat of the same
    // notification); one without a time or under the pointer stays as it is
    function restartPeek(): void {
        if (mode !== "peek")
            return;
        peekTimer.stop();
        if (!peekHeld && peekDuration > 0) {
            peekTimer.interval = peekDuration;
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
    // falls back to the peek's own state; with that off too the peek just
    // ends.
    function openPeekTarget(target: string): void {
        if (mode !== "peek")
            return;
        const own = peekTargets[peekKind];
        let m = target || own;
        if (!modes.includes(m) || m === "rest" || m === "peek" || !enabled(m)) {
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
        mode = m;
        pinned = true;
    }

    // A peek target that is no view could never open
    function checkPeekTargets(): void {
        for (const kind of Object.keys(peekTargets)) {
            if (!Views.ids.includes(peekTargets[kind]))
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

    Timer {
        id: peekTimer

        // A toggle or a click may have opened something else meanwhile
        onTriggered: if (root.mode === "peek")
            root.closeWith("timeout")
    }
}
