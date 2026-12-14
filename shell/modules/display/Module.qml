// Display: the brightness of the laptop's panel, external monitors (DDC/CI)
// and the keyboard light (Brightness.qml), set by the brightness keys
// (`brightness` IPC) with a level peek. No panel of its own: the sliders
// are in the sound module's panel.
import QtQuick

import qs.registry

ModuleSpec {
    name: "display"
    prefixes: ["display", "brightness"]
    deps: ["ddcutil"]
    settings: [
        Key {
            key: "display.enable"
            value: true
            label: "Display"
            doc: "the display module: brightness of the laptop's panel, external monitors (DDC/CI) and the "
                + "keyboard light, the brightness keys (`myelin ipc call brightness`) and their peeks, and the "
                + "brightness sliders in the sound panel. `false` turns it off."
        },
        Key {
            id: displayStep

            key: "display.step"
            value: 5
            min: 1
            max: 50
            integer: true
            unit: "%"
            label: "Step"
            doc: "percent per key press (1 to 50)."
        },
        Key {
            id: displayDdc

            key: "display.ddc"
            value: true
            label: "External monitors"
            doc: "external monitors over DDC/CI (ddcutil)."
        },
        Key {
            key: "brightness.keys"
            value: "all"
            oneOf: ["all", "focused"]
            label: "Keys change"
            doc: "what the brightness keys change: `\"all\"` displays or the one on the `\"focused\"` "
                + "output (all when that output has none)."
        },
        Key {
            key: "brightness.curve"
            value: "exponential"
            oneOf: ["exponential", "linear"]
            label: "Curve"
            doc: "the laptop panel's levels: `\"exponential\"` (like `brightnessctl -e`) or `\"linear\"`; "
                + "external monitors and the keyboard light are always linear."
        },
        Key {
            key: "brightness.exponent"
            value: 4
            min: 1
            max: 10
            label: "Exponent"
            doc: "the exponential curve's exponent (1 to 10; brightnessctl's `-e` is 4)."
        },
        Key {
            key: "brightness.min"
            value: 1
            min: 0
            integer: true
            label: "Lowest level"
            doc: "the lowest raw value the panel is set to (a whole number, 0 or more; 0 allows off)."
        },
        Renamed {
            key: "brightness.step"
            to: displayStep
        },
        Renamed {
            key: "brightness.ddc"
            to: displayDdc
        },
        // 1 to 199 count as 200 (Brightness.qml)
        Key {
            key: "brightness.poll"
            value: 1000
            min: 0
            max: 60000
            integer: true
            unit: "ms"
            label: "Read every"
            doc: "ms between reads of the panel's and the keyboard light's files, for changes their watch "
                + "misses (0 to 60000; 0: off; below 200 counts as 200)."
            advanced: true
        }
    ]
    // A click on one opens the sound panel (the sliders); without the sound
    // module it just ends the peek
    peeks: [
        // A brightness key: { level }
        PeekSpec {
            kind: "brightness"
            shape: "level"
            rank: "level"
            opens: "sound"
            fullscreen: "level"
            present: d => ({
                    icon: "sun",
                    value: d.level
                })
        },
        // A keyboard light key: { level }
        PeekSpec {
            kind: "keyboard"
            shape: "level"
            rank: "level"
            opens: "sound"
            fullscreen: "level"
            present: d => ({
                    icon: "keyboard",
                    value: d.level
                })
        }
    ]
}
