pragma Singleton

import QtQuick
import Quickshell

// Mock: sample data, touches nothing on the system. A real backend replaces this
// file and keeps the interface.
Singleton {
    readonly property string name: "server"
    readonly property bool reachable: true
    readonly property string uptime: "14d"
    readonly property int cpu: 22
    readonly property int disk: 61
    readonly property var services: [
        { name: "web", running: true },
        { name: "db", running: true },
        { name: "backup", running: true },
        { name: "metrics", running: false }
    ]
}
