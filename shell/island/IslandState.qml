pragma Singleton

import QtQuick
import Quickshell

// What the island shows. IPC, hover and (later) events only go through here.
Singleton {
    id: root

    // Known modes; each has a view in IslandBody
    readonly property list<string> modes: ["rest", "bar", "launcher", "sound", "network", "notifications", "clipboard", "wallpaper", "power", "media", "vpn", "server"]

    property string mode: "rest"
    readonly property bool expanded: mode !== "rest"

    // Opened by hovering: closes again when the pointer leaves the island
    property bool hoverOpened: false

    function open(m: string, byHover: bool): void {
        if (!modes.includes(m)) {
            console.warn("island: unknown mode", m);
            return;
        }
        mode = m;
        hoverOpened = byHover ?? false;
    }

    function close(): void {
        mode = "rest";
        hoverOpened = false;
    }

    // Pin the bar open, or close whatever is pinned
    function toggle(): void {
        if (expanded && !hoverOpened)
            close();
        else
            open("bar", false);
    }

    // Open a panel, or go back to the bar if it is already open
    function togglePanel(m: string): void {
        open(mode === m ? "bar" : m, false);
    }

    // Walk through everything except rest
    function step(delta: int): void {
        const list = modes.slice(1);
        const index = Math.max(0, list.indexOf(mode));
        open(list[(index + delta + list.length) % list.length], false);
    }
}
