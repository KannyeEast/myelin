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
// a compact view of one event that closes after a few seconds.
Singleton {
    id: root

    // Known modes; each has a view in IslandBody. "peek" opens only through peek().
    readonly property list<string> modes: ["rest", "peek", "bar", "launcher", "sound", "network", "notifications", "clipboard", "wallpaper", "power", "media", "vpn", "server"]

    property string mode: "rest"
    readonly property bool expanded: mode !== "rest"

    // Opened on purpose; see above
    property bool pinned: false
    readonly property bool hoverOpened: expanded && mode !== "peek" && !pinned

    // What the peek shows: "volume" { level, muted }, "media" { title, artist },
    // "notification" { summary }
    property string peekKind: ""
    property var peekData: ({})

    // The pointer is on the island (Island sets it through holdPeek()): a
    // peek under it waits, also when a new event comes in meanwhile
    property bool peekHeld: false

    // A tray item's menu is open: the island stays open under it (TrayItem sets it)
    property bool trayMenuOpen: false

    // The state a click on a peek opens
    readonly property var peekTargets: ({
            volume: "sound",
            media: "media",
            notification: "notifications"
        })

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
        mode = m;
        pinned = !(byHover ?? false);
    }

    function close(): void {
        mode = "rest";
        pinned = false;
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
    // never over something the user opened; a second peek restarts the time.
    function peek(kind: string, data: var): void {
        if (mode !== "rest" && mode !== "peek")
            return;
        if (!(kind in peekTargets)) {
            console.warn("island: unknown peek kind", kind);
            return;
        }
        peekKind = kind;
        peekData = data;
        mode = "peek";
        pinned = false;
        peekTimer.interval = Settings.peekDurations[kind];
        if (peekHeld)
            peekTimer.stop();
        else
            peekTimer.restart();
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
            peekTimer.restart();
    }

    // A click on the peek: the full state behind it, pinned
    function openPeekTarget(): void {
        if (mode === "peek")
            open(peekTargets[peekKind], false);
    }

    Timer {
        id: peekTimer

        // A toggle or a click may have opened something else meanwhile
        onTriggered: if (root.mode === "peek")
            root.close()
    }
}
