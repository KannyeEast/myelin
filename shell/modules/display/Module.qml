// Display: the brightness of the laptop's panel, external monitors (DDC/CI)
// and the keyboard light (Brightness.qml) as a panel with a dock icon, set
// by the brightness keys (`brightness` IPC) with a level peek.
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
                + "keyboard light, as the display panel and its dock icon, the brightness keys (`myelin ipc call "
                + "brightness`) and their peeks. `false` turns it off."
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
            doc: "percent per brightness key, and per scroll tick or Left/Right key on the display panel's "
                + "sliders (1 to 50)."
        },
        Key {
            id: displayMin

            key: "display.min"
            value: 1
            min: 0
            max: 100
            integer: true
            unit: "%"
            label: "Lowest level"
            doc: "the lowest level of the laptop's panel, in percent (0 to 100, through `brightness.curve`); "
                + "never below one raw step, so the panel never goes black."
        },
        Key {
            id: displayDdc

            key: "display.ddc"
            value: true
            label: "External monitors"
            doc: "external monitors over DDC/CI (ddcutil)."
        },
        // At most 10: Brightness steps a keyboard light of up to 10 levels
        // one level per key
        Key {
            key: "display.keyboardSteps"
            value: 4
            min: 0
            max: 10
            integer: true
            label: "Keyboard light steps"
            doc: "a keyboard light with at most this many levels above off shows as steps on the display "
                + "panel, one with more as a slider (0 to 10; 0: always the slider)."
        },
        Key {
            key: "brightness.keys"
            value: "focused"
            oneOf: ["all", "focused"]
            label: "Keys change"
            doc: "what the brightness keys change: the display on the `\"focused\"` output (all when that "
                + "output has none) or `\"all\"` displays; with the display panel's Linked on, the others "
                + "follow the focused one either way."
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
        // An old key in the panel's raw units, not percent: nothing is
        // written to display.min, Brightness asks Settings.resolved()
        Key {
            key: "brightness.min"
            value: 1
            min: 0
            integer: true
            replacedBy: displayMin.key
            resolve: old => old
            doc: "an old key, still read: while it is set (away from 1), it wins over `display.min`, with a "
                + "warning in the log: the lowest raw value the panel is set to (a whole number, 0 or more; 0 "
                + "allows off)."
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
    panels: [
        PanelSpec {
            name: "display"
            title: "Display"
            icon: "monitor"
            group: "look"
            order: 5
            view: Qt.resolvedUrl("DisplayView.qml")
        }
    ]
    // A click on one opens the display panel
    peeks: [
        // A brightness key: { level }
        PeekSpec {
            kind: "brightness"
            shape: "level"
            rank: "level"
            opens: "display"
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
            opens: "display"
            fullscreen: "level"
            present: d => ({
                    icon: "keyboard",
                    value: d.level
                })
        }
    ]
}
