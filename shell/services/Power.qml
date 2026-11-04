pragma Singleton

import QtQuick
import Quickshell

// Mock: sample data, touches nothing on the system. A real backend replaces this
// file and keeps the interface.
Singleton {
    readonly property var actions: [
        { id: "lock", label: "Lock", danger: false },
        { id: "sleep", label: "Sleep", danger: false },
        { id: "restart", label: "Restart", danger: false },
        { id: "shutdown", label: "Shut down", danger: true },
        { id: "logout", label: "Log out", danger: false }
    ]

    function run(id: string): void {
        console.log("mock: power action", id);
    }
}
