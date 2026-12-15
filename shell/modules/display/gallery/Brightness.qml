pragma Singleton

import QtQuick
import Quickshell

import qs.services

// Gallery fixture for modules/display/Brightness.qml: the world's displays
// and keyboard light (Fixture, in qs.services) as plain objects { kind,
// label, output, level, target, max }; nothing is written.
//
// world.brightness: { displays: [{ label, output, level, max }], keyboard:
// { level, max } | null } (output "" and max 100 when left out; a keyboard
// light's max 3)
Singleton {
    id: root

    readonly property var data: Fixture.world.brightness ?? {}

    readonly property var displays: (data.displays ?? []).map(d => root.device("backlight", d.label, d.output ?? "", d.level, d.max ?? 100))
    readonly property var keyboard: data.keyboard ? device("leds", "Keyboard", "", data.keyboard.level, data.keyboard.max ?? 3) : null

    property bool viewing: false

    function device(kind: string, label: string, output: string, level: real, max: int): var {
        return {
            kind: kind,
            label: label,
            output: output,
            level: level,
            target: Math.round(level * max),
            max: max
        };
    }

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
