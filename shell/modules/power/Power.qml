pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

import qs.services

// Power actions: the shell's own lock screen (Lock), logind (systemctl) and the
// compositor (log out); the power profile from power-profiles-daemon. The
// battery is the core's (services/Battery.qml): the bar reads it.
Singleton {
    id: root

    readonly property var actions: [
        { id: "lock", label: "Lock", danger: false },
        { id: "sleep", label: "Sleep", danger: false },
        { id: "restart", label: "Restart", danger: false },
        { id: "shutdown", label: "Shut down", danger: true },
        { id: "logout", label: "Log out", danger: false }
    ]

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
