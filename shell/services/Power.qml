pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

// Power actions: the shell's own lock screen (Lock), logind (systemctl) and the
// compositor (log out); the battery from UPower, the power profile from
// power-profiles-daemon.
Singleton {
    id: root

    readonly property var actions: [
        { id: "lock", label: "Lock", danger: false },
        { id: "sleep", label: "Sleep", danger: false },
        { id: "restart", label: "Restart", danger: false },
        { id: "shutdown", label: "Shut down", danger: true },
        { id: "logout", label: "Log out", danger: false }
    ]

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

    // Set once at start by the check below. PowerProfiles is only touched when
    // true: without the daemon it would log a warning on first use.
    property bool profilesAvailable: false
    readonly property int profile: profilesAvailable ? PowerProfiles.profile : PowerProfile.Balanced
    readonly property bool hasPerformance: profilesAvailable && PowerProfiles.hasPerformanceProfile

    function setProfile(value: int): void {
        if (profilesAvailable)
            PowerProfiles.profile = value;
    }

    function run(id: string): void {
        if (id === "lock")
            Lock.lock();
        else if (id === "sleep")
            Quickshell.execDetached(["systemctl", "suspend"]);
        else if (id === "restart")
            Quickshell.execDetached(["systemctl", "reboot"]);
        else if (id === "shutdown")
            Quickshell.execDetached(["systemctl", "poweroff"]);
        else if (id === "logout")
            Compositor.quit();
    }

    // power-profiles-daemon present? A method call (not `busctl status`), so
    // D-Bus activates the daemon if it isn't running yet. Checked once, as
    // Quickshell doesn't retry either. A missing busctl sends no exited(), so
    // the switcher stays hidden.
    Process {
        running: true
        command: ["busctl", "--system", "get-property", "org.freedesktop.UPower.PowerProfiles", "/org/freedesktop/UPower/PowerProfiles", "org.freedesktop.UPower.PowerProfiles", "ActiveProfile"]
        onExited: code => root.profilesAvailable = code === 0
    }
}
