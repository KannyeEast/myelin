pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.UPower

import qs.services

// Gallery fixture for modules/power/Power.qml: the world's power profiles
// (Fixture, in qs.services); the actions do nothing.
Singleton {
    id: root

    readonly property var data: Fixture.world.power ?? {}

    // Same list as the real one
    readonly property var actions: [
        {
            id: "lock",
            label: "Lock",
            danger: false
        },
        {
            id: "sleep",
            label: "Sleep",
            danger: false
        },
        {
            id: "restart",
            label: "Restart",
            danger: false
        },
        {
            id: "shutdown",
            label: "Shut down",
            danger: true
        },
        {
            id: "logout",
            label: "Log out",
            danger: false
        }
    ]

    readonly property bool profilesAvailable: data.profiles ?? false
    readonly property int profile: {
        const p = data.profile ?? "balanced";
        return p === "saver" ? PowerProfile.PowerSaver : p === "performance" ? PowerProfile.Performance : PowerProfile.Balanced;
    }
    readonly property bool hasPerformance: profilesAvailable && (data.performance ?? true)

    function setProfile(value: int): void {
    }

    function run(id: string): void {
    }
}
