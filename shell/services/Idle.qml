pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Wayland

// What happens after a while without input (ext-idle-notify; replaces
// swayidle), each stage a time in seconds from the last input (0 = off):
// idle.lock locks, idle.monitorsOff powers the monitors off (input powers
// them on again), idle.suspend suspends, and idle.dim dims the screens that
// many seconds before the lock stage (lock/IdleDim shows a DimWindow per
// monitor while `dimmed`, and lifts it on the first input). Every stage
// respects idle inhibitors: an app that inhibits idle (a playing video)
// holds them all off; with idle.inhibitWhenPlaying a
// playing media player does too, while the media module is on. While locked, the lock stage has nothing to
// do and the others run as usual (only the lock surface is shown then, so
// apps' inhibitors stop counting).
Singleton {
    id: root

    // On (IPC idle keepAwake, the power panel's Awake): no stage runs; gone
    // after a restart
    property bool keepAwake: false

    readonly property var config: Settings.idle
    readonly property bool playing: config.inhibitWhenPlaying && Bus.mediaPlaying
    readonly property bool running: !keepAwake && !playing
    readonly property bool dimmed: dimStage.isIdle && !Lock.active
    // While dimmed: when the lock stage will lock (Date.now() ms; the dim
    // stage's time came that much before it); 0 otherwise
    property real lockAt: 0
    onDimmedChanged: lockAt = dimmed ? Date.now() + (config.lock - dimStage.timeout) * 1000 : 0

    function lockIdle(idle: bool): void {
        if (idle)
            Lock.lock();
    }

    function monitorsIdle(idle: bool): void {
        if (idle)
            Compositor.powerOffMonitors();
        else
            Compositor.powerOnMonitors();
    }

    function suspendIdle(idle: bool): void {
        if (idle)
            Quickshell.execDetached(["systemctl", "suspend"]);
    }

    IdleMonitor {
        id: lockStage

        enabled: root.running && root.config.lock > 0
        timeout: root.config.lock
        respectInhibitors: true
        onIsIdleChanged: root.lockIdle(lockStage.isIdle)
    }

    IdleMonitor {
        id: monitorsStage

        enabled: root.running && root.config.monitorsOff > 0
        timeout: root.config.monitorsOff
        respectInhibitors: true
        onIsIdleChanged: root.monitorsIdle(monitorsStage.isIdle)
    }

    // Before the lock stage; with the lock stage off there is nothing to
    // warn about
    IdleMonitor {
        id: dimStage

        enabled: root.running && root.config.dim > 0 && root.config.lock > 0
        timeout: Math.max(1, root.config.lock - root.config.dim)
        respectInhibitors: true
    }

    IdleMonitor {
        id: suspendStage

        enabled: root.running && root.config.suspend > 0
        timeout: root.config.suspend
        respectInhibitors: true
        onIsIdleChanged: root.suspendIdle(suspendStage.isIdle)
    }
}
