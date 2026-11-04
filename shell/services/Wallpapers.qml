pragma Singleton

import QtQuick
import Quickshell

// Mock: sample data, touches nothing on the system. A real backend replaces this
// file and keeps the interface.
Singleton {
    readonly property var items: [
        { name: "Dusk", top: "#3b2a4a", bottom: "#d9734a" },
        { name: "Forest", top: "#1f3a33", bottom: "#6f8f5a" },
        { name: "Dune", top: "#7a4a2a", bottom: "#e0b070" },
        { name: "Night", top: "#141a2a", bottom: "#3f5a7a" },
        { name: "Ember", top: "#2a1410", bottom: "#b0482a" }
    ]
    property int current: 1

    function setCurrent(index: int): void {
        current = (index + items.length) % items.length;
    }
}
