pragma Singleton

import QtQuick
import Quickshell

// Mock: sample data, touches nothing on the system. A real backend replaces this
// file and keeps the interface.
Singleton {
    property bool connected: true
    property string location: "Amsterdam"
    property bool killSwitch: true
    readonly property var servers: [
        { name: "Amsterdam", latency: "12ms" },
        { name: "Frankfurt", latency: "18ms" },
        { name: "New York", latency: "84ms" }
    ]

    function connect(server: string): void {
        location = server;
        connected = true;
    }

    function disconnect(): void {
        connected = false;
    }

    function setKillSwitch(enabled: bool): void {
        killSwitch = enabled;
    }
}
