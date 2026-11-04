pragma Singleton

import QtQuick
import Quickshell

// Mock: sample data, touches nothing on the system. A real backend replaces this
// file and keeps the interface.
Singleton {
    readonly property var entries: [
        { text: "https://github.com/YaLTeR/niri", kind: "link" },
        { text: "niri msg action focus-workspace 2", kind: "cmd" },
        { text: "Grocery list: eggs, rice, tea", kind: "text" },
        { text: "screenshot-2026-11-04.png", kind: "2 MiB" }
    ]

    function search(query: string): var {
        const q = query.toLowerCase();
        return entries.filter(e => e.text.toLowerCase().includes(q));
    }

    function copy(entry: var): void {
        console.log("mock: copy", entry.text);
    }
}
