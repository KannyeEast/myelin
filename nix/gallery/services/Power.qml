pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.UPower

// Gallery fixture for services/Power.qml: the world's battery and power
// profiles; the actions do nothing.
Singleton {
    id: root

    readonly property var data: Fixture.world.power ?? {}
    readonly property var battery: data.battery ?? null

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

    // Same rule as the real one (bar.battery); `laptop: false` in the world
    // is another power source (a UPS)
    readonly property bool hasBattery: battery !== null && (Settings.bar.battery === "always" || Settings.bar.battery === "auto" && (battery.laptop ?? true))
    readonly property real batteryLevel: hasBattery ? battery.level : 0
    readonly property bool charging: hasBattery && battery.charging
    readonly property real timeToEmpty: hasBattery ? battery.timeToEmpty ?? 0 : 0
    readonly property real timeToFull: hasBattery ? battery.timeToFull ?? 0 : 0
    readonly property bool batteryLow: hasBattery && !battery.charging && batteryLevel < Settings.battery.low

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
