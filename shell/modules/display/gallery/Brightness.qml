pragma Singleton

import QtQuick
import Quickshell

import qs.services

// Gallery fixture for modules/display/Brightness.qml: the world's displays
// and keyboard light (Fixture, in qs.services) as plain objects { kind,
// label, output, level, target, max, waiting }, and Linked; nothing is
// written.
//
// world.brightness: { displays: [{ label, output, level, max, waiting }],
// keyboard: { level, max } | null, linked } (output "", max 100, waiting
// and linked false when left out; a keyboard light's max 2)
Singleton {
    id: root

    readonly property var data: Fixture.world.brightness ?? {}

    readonly property var displays: (data.displays ?? []).map(d => root.device("backlight", d.label, d.output ?? "", d.level, d.max ?? 100, d.waiting ?? false))
    readonly property var keyboard: data.keyboard ? device("leds", "Keyboard", "", data.keyboard.level, data.keyboard.max ?? 2, false) : null

    property bool viewing: false
    property bool linked: data.linked ?? false

    function device(kind: string, label: string, output: string, level: real, max: int, waiting: bool): var {
        return {
            kind: kind,
            label: label,
            output: output,
            level: level,
            target: Math.round(level * max),
            max: max,
            waiting: waiting
        };
    }

    function levelOf(d: var, raw: int): real {
        return d && d.max > 0 ? Math.max(0, Math.min(raw, d.max)) / d.max : 0;
    }

    function setLevel(d: var, level: real): void {
    }

    function lead(d: var, level: real): void {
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
