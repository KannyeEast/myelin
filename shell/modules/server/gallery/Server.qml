pragma Singleton

import QtQuick
import Quickshell

import qs.services

// Gallery fixture for modules/server/Server.qml (itself a mock): the world's
// server (Fixture, in qs.services).
Singleton {
    readonly property var data: Fixture.world.server ?? {}

    readonly property string name: data.name ?? ""
    readonly property bool reachable: data.reachable ?? false
    readonly property string uptime: data.uptime ?? ""
    readonly property int cpu: data.cpu ?? 0
    readonly property int disk: data.disk ?? 0
    readonly property var services: data.services ?? []
}
