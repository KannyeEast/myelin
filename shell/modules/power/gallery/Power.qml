pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.UPower

import qs.lib
import qs.services

import "Actions.js" as Actions

// Gallery fixture for modules/power/Power.qml: the world's power profiles
// (Fixture, in qs.services); the actions power.actions names, which do
// nothing.
Singleton {
    id: root

    readonly property var data: Fixture.world.power ?? {}

    readonly property var actions: Actions.pick(Settings.valueAt("power.actions"), Log)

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
