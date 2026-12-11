pragma Singleton

import QtQuick
import Quickshell

import qs.services

// What the island shows. IPC, hover and events only go through here.
//
// A state is either pinned (opened on purpose: keybind/IPC, a dock click, the
// synth) or hover-opened (the bar, shown while the pointer is over the notch).
// A pinned state takes the keyboard, closes on Escape and on a click outside,
// and closes on its own a while after the pointer left it (Island.qml). A
// hover-opened bar closes shortly after the pointer leaves. A peek is neither:
// a compact view of one event that closes after a few seconds (a notification
// without a timeout, e.g. a critical one, stays until clicked or dismissed).
Singleton {
    id: root

    // Known modes; each has a view in IslandBody. "peek" opens only through peek().
    readonly property list<string> modes: ["rest", "peek", "bar", "launcher", "sound", "network", "notifications", "clipboard", "wallpaper", "power", "media", "vpn", "server"]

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
    // another: Notifications.clickTarget)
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

    function open(m: string, byHover: bool): void {
        if (m === "peek") {
            console.warn("island: peek opens on events only, not by open()");
            return;
        }
        if (!modes.includes(m)) {
            console.warn("island: unknown mode", m);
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
    // notification back in the queue to peek again.
    function openPeekTarget(target: string): void {
        if (mode !== "peek")
            return;
        const own = peekTargets[peekKind];
        let m = target || own;
        if (!modes.includes(m) || m === "rest" || m === "peek") {
            console.warn("island: a peek click can't open", m, "- opening", own);
            m = own;
        }
        endPeek("clicked");
        mode = m;
        pinned = true;
    }

    Timer {
        id: peekTimer

        // A toggle or a click may have opened something else meanwhile
        onTriggered: if (root.mode === "peek")
            root.closeWith("timeout")
    }
}
