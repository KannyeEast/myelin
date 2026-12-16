pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.UPower

// The battery from UPower, read by the bar's battery part and the power
// panel's battery line.
Singleton {
    id: root

    // UPower's display device sums up all batteries; on a desktop it is no
    // laptop battery, or a UPS when one is attached. It may be handed out
    // before its first query (ready).
    readonly property UPowerDevice battery: UPower.displayDevice
    // A battery to show (the power panel's line): a laptop battery, or with
    // bar.battery "always" whatever the display device is while one is
    // present (never a 0 % for none); "off" hides only the bar's
    readonly property bool present: battery.ready && battery.isPresent && (battery.isLaptopBattery || Settings.bar.battery === "always")
    // The bar shows it (bar.battery): "auto" a laptop battery only, "always"
    // any present one, "off" none
    readonly property bool hasBattery: present && Settings.bar.battery !== "off"
    // 0..1
    readonly property real batteryLevel: present ? battery.percentage : 0
    // On AC rather than "Charging": a charge threshold holds the battery in
    // PendingCharge while plugged in
    readonly property bool charging: present && !UPower.onBattery
    // UPower's estimates in seconds, 0 when it has none: until empty while
    // on battery, until full while charging
    readonly property real timeToEmpty: present ? battery.timeToEmpty : 0
    readonly property real timeToFull: present ? battery.timeToFull : 0
    // Red in the bar and the panel's line below battery.low
    readonly property bool batteryLow: present && UPower.onBattery && batteryLevel < Settings.battery.low
}
