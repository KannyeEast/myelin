pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Short names of keyboard layouts, for the bar's layout part (through
// Compositor) and the lock screen: "English (US)" -> "EN". The names come
// from xkb-layouts.json next to this file, which the package builds from
// xkeyboard-config's descriptions and their indicators (nix/xkb-layouts.py);
// a name it doesn't know, or every name when the file is missing (the shell
// run from the repo), gets its first two letters.
Singleton {
    id: root

    // Layout description -> indicator ("German (no dead keys)" -> "de")
    readonly property var names: parse(file.text())

    function parse(text: string): var {
        try {
            const v = JSON.parse(text);
            return v !== null && typeof v === "object" ? v : {};
        } catch (e) {
            return {};
        }
    }

    // The short name of a layout name, upper case
    function shortName(name: string): string {
        const known = root.names[name];
        return (typeof known === "string" && known !== "" ? known : name.trim().substring(0, 2)).toUpperCase();
    }

    FileView {
        id: file

        path: Quickshell.shellPath("services/xkb-layouts.json")
        blockLoading: true
        printErrors: false
    }
}
