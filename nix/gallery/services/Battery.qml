pragma Singleton

import QtQuick
import Quickshell

// Gallery fixture for services/Battery.qml: the world's battery
// (world.power.battery).
Singleton {
    id: root

    readonly property var battery: Fixture.world.power?.battery ?? null

    // Same rules as the real one (present: the panel's line; hasBattery:
    // the bar's, bar.battery); `laptop: false` in the world is another power
    // source (a UPS)
    readonly property bool present: battery !== null && ((battery.laptop ?? true) || Settings.bar.battery === "always")
    readonly property bool hasBattery: present && Settings.bar.battery !== "off"
    readonly property real batteryLevel: present ? battery.level : 0
    readonly property bool charging: present && battery.charging
    readonly property real timeToEmpty: present ? battery.timeToEmpty ?? 0 : 0
    readonly property real timeToFull: present ? battery.timeToFull ?? 0 : 0
    readonly property bool batteryLow: present && !battery.charging && batteryLevel * 100 < Settings.battery.low
}
