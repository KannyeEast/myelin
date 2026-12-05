pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

// Power actions over logind (loginctl, systemctl) and the compositor (log out),
// the battery from UPower, the power profile from power-profiles-daemon.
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
    // laptop battery. It may be handed out before its first query (ready).
    readonly property UPowerDevice battery: UPower.displayDevice
    readonly property bool hasBattery: battery.ready && battery.isPresent && battery.isLaptopBattery
    // 0..1
    readonly property real batteryLevel: hasBattery ? battery.percentage : 0
    // On AC rather than "Charging": a charge threshold holds the battery in
    // PendingCharge while plugged in
    readonly property bool charging: hasBattery && !UPower.onBattery
    readonly property bool batteryLow: hasBattery && UPower.onBattery && batteryLevel < 0.15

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
            lock.running = true;
        else if (id === "sleep")
            Quickshell.execDetached(["systemctl", "suspend"]);
        else if (id === "restart")
            Quickshell.execDetached(["systemctl", "reboot"]);
        else if (id === "shutdown")
            Quickshell.execDetached(["systemctl", "poweroff"]);
        else if (id === "logout")
            Compositor.quit();
    }

    // Whatever locks the session today listens to logind's Lock signal. A
    // Process, not execDetached, so a refusal (e.g. myelin running as a user
    // service outside the login session) shows up in the log.
    Process {
        id: lock

        property string lastError: ""

        command: ["loginctl", "lock-session"]
        onExited: code => {
            if (code !== 0)
                console.warn("power: loginctl lock-session failed:", lock.lastError);
            lock.lastError = "";
        }

        stderr: SplitParser {
            onRead: line => lock.lastError = line
        }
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
