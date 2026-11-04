pragma Singleton

import QtQuick
import Quickshell

// Mock: sample data, touches nothing on the system. A real backend replaces this
// file and keeps the interface.
Singleton {
    readonly property var entries: [
        { name: "Terminal", category: "Terminal", color: "#ee6a4c" },
        { name: "Firefox", category: "Browser", color: "#d98a3d" },
        { name: "Files", category: "Files", color: "#8f8378" },
        { name: "Music", category: "Audio", color: "#58a875" },
        { name: "Settings", category: "System", color: "#8f8378" },
        { name: "Mail", category: "Messaging", color: "#5f93c4" }
    ]

    function search(query: string): var {
        const q = query.toLowerCase();
        return entries.filter(e => e.name.toLowerCase().includes(q) || e.category.toLowerCase().includes(q));
    }

    function launch(entry: var): void {
        console.log("mock: launch", entry.name);
    }
}
