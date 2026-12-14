pragma Singleton

import QtQuick
import Quickshell

import qs.services

// Gallery fixture for modules/vpn/Vpn.qml (itself a mock): the world's
// vpn (Fixture, in qs.services).
Singleton {
    readonly property var data: Fixture.world.vpn ?? {}

    readonly property bool connected: data.connected ?? false
    readonly property string location: data.location ?? ""
    readonly property bool killSwitch: data.killSwitch ?? false
    readonly property var servers: data.servers ?? []

    function connect(server: string): void {
    }

    function disconnect(): void {
    }

    function setKillSwitch(enabled: bool): void {
    }
}
