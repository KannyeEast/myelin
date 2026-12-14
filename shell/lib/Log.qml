pragma Singleton

import QtQuick
import Quickshell

// Warnings in the shell's log. Every layer may use it; it imports only Qt
// and Quickshell (the layer rule of shell/lib/).
Singleton {
    // The keys warned about, a set per tag
    readonly property var warned: new Map()

    // Logs "<tag>: <text>" the first time `key` comes with `tag`; later
    // calls with the same tag and key log nothing. Each tag has its own
    // keys: the same key under another tag warns again.
    function warnOnce(tag: string, key: string, text: string): void {
        let keys = warned.get(tag);
        if (keys === undefined) {
            keys = new Set();
            warned.set(tag, keys);
        }
        if (keys.has(key))
            return;
        keys.add(key);
        console.warn(tag + ":", text);
    }
}
