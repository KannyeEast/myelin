pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.UPower

// The battery from UPower, read by the bar's battery part.
Singleton {
    id: root

    // UPower's display device sums up all batteries; on a desktop it is no
    // laptop battery, or a UPS when one is attached. It may be handed out
    // before its first query (ready).
    readonly property UPowerDevice battery: UPower.displayDevice
    // The bar shows a battery (bar.battery): "auto" a laptop battery only,
    // "always" whatever the display device is while one is present (never
    // a 0 % for none), "off" none
    readonly property bool hasBattery: battery.ready && battery.isPresent && (Settings.bar.battery === "always" || Settings.bar.battery === "auto" && battery.isLaptopBattery)
    // 0..1
    readonly property real batteryLevel: hasBattery ? battery.percentage : 0
    // On AC rather than "Charging": a charge threshold holds the battery in
    // PendingCharge while plugged in
    readonly property bool charging: hasBattery && !UPower.onBattery
    // UPower's estimates in seconds, 0 when it has none: until empty while
    // on battery, until full while charging
    readonly property real timeToEmpty: hasBattery ? battery.timeToEmpty : 0
    readonly property real timeToFull: hasBattery ? battery.timeToFull : 0
    // Red in the bar below battery.low
    readonly property bool batteryLow: hasBattery && UPower.onBattery && batteryLevel < Settings.battery.low
}
