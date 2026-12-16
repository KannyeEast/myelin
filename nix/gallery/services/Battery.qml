pragma Singleton

import QtQuick
import Quickshell

// Gallery fixture for services/Battery.qml: the world's battery
// (world.power.battery).
Singleton {
    id: root

    readonly property var battery: Fixture.world.power?.battery ?? null

    // Same rule as the real one (bar.battery); `laptop: false` in the world
    // is another power source (a UPS)
    readonly property bool hasBattery: battery !== null && (Settings.bar.battery === "always" || Settings.bar.battery === "auto" && (battery.laptop ?? true))
    readonly property real batteryLevel: hasBattery ? battery.level : 0
    readonly property bool charging: hasBattery && battery.charging
    readonly property real timeToEmpty: hasBattery ? battery.timeToEmpty ?? 0 : 0
    readonly property real timeToFull: hasBattery ? battery.timeToFull ?? 0 : 0
    readonly property bool batteryLow: hasBattery && !battery.charging && batteryLevel < Settings.battery.low
}
