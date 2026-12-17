pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import Quickshell.Services.UPower

import qs.lib

// The battery from UPower, read by the bar's battery part and the power
// panel's battery line, and the low-battery notice. shell.qml reads it at
// start, so the notice runs without either.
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
    // Red in the bar and the panel's line below battery.low (percent)
    readonly property bool batteryLow: present && UPower.onBattery && batteryLevel * 100 < Settings.battery.low

    // The low-battery notice is still to come in this discharge: spent when
    // posted, armed again when the charger is plugged in or out. A hot
    // reload of the shell's source makes a new Battery, so a reload while low
    // posts once more (an installed shell's files never change)
    property bool noticeDue: true

    // A turn later: UPower's other values of the same update (the estimate)
    // have landed by then
    onBatteryLowChanged: Qt.callLater(notice)
    onChargingChanged: noticeDue = true

    // The notice waits for a notifications provider: one coming while the
    // battery is low (the notifications module turned on) posts it then
    Connections {
        target: Bus

        function onNotificationsChanged(): void {
            root.notice();
        }
    }

    // The low-battery notice: a critical notification from "Battery" once
    // per discharge, when a laptop battery falls below battery.low on battery
    // or the shell starts so (never another power source: a UPS on battery is
    // a power cut, no charger to plug in); posted only with a provider
    // (Bus.notifications: the notifications module)
    function notice(): void {
        if (!batteryLow || !battery.isLaptopBattery || !noticeDue || Bus.notifications === null)
            return;
        noticeDue = false;
        const left = Format.percent(batteryLevel) + " left" + (timeToEmpty > 0 ? ", about " + Format.duration(timeToEmpty) : "");
        Bus.notify({
            appName: "Battery",
            summary: "Battery low",
            body: left + ". Plug in the charger.",
            urgency: NotificationUrgency.Critical
        });
    }
}
