pragma Singleton

import QtQuick
import Quickshell

import qs.services

// Gallery fixture for modules/display/Brightness.qml: the world's displays
// and keyboard light (Fixture, in qs.services) as plain objects { label,
// level, max }; nothing is written.
//
// world.brightness: { displays: [{ label, level }], keyboard: { level } | null }
Singleton {
    id: root

    readonly property var data: Fixture.world.brightness ?? {}

    readonly property var displays: (data.displays ?? []).map(d => ({
                kind: "backlight",
                label: d.label,
                level: d.level,
                target: Math.round(d.level * 100),
                max: 100
            }))
    readonly property var keyboard: data.keyboard ? {
        kind: "leds",
        label: "keyboard",
        level: data.keyboard.level,
        target: Math.round(data.keyboard.level * 3),
        max: 3
    } : null

    property bool viewing: false

    function levelOf(d: var, raw: int): real {
        return d && d.max > 0 ? Math.max(0, Math.min(raw, d.max)) / d.max : 0;
    }

    function setLevel(d: var, level: real): void {
    }

    function step(dir: int, output: string): var {
        return null;
    }

    function setPercent(percent: int, output: string): var {
        return null;
    }

    function stepKeyboard(dir: int): var {
        return null;
    }

    function describe(): string {
        return "";
    }
}
