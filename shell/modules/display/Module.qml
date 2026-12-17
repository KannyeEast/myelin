// Display: the brightness of the laptop's panel, external monitors (DDC/CI)
// and the keyboard light (Brightness.qml) as a panel with a dock icon, set
// by the brightness keys (`brightness` IPC) with a level peek.
import QtQuick

import qs.registry

ModuleSpec {
    name: "display"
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
            key: "display.min"
            value: 1
            min: 0
            max: 100
            integer: true
            unit: "%"
            label: "Lowest level"
            doc: "the lowest level of the laptop's panel, in percent (0 to 100, through `display.exponent`); "
                + "never below one raw step, so the panel never goes black."
        },
        Key {
            key: "display.ddc"
            value: true
            label: "External monitors"
            doc: "external monitors over DDC/CI (ddcutil)."
        },
        Key {
            key: "display.keys"
            value: "focused"
            oneOf: ["all", "focused"]
            label: "Keys change"
            doc: "what the brightness keys change: the display on the `\"focused\"` output (all when that "
                + "output has none) or `\"all\"` displays; with the display panel's Linked on, the others "
                + "follow the focused one either way."
        },
        Key {
            key: "display.exponent"
            value: 4
            step: 0.5
            min: 1
            max: 10
            label: "Exponent"
            doc: "the laptop panel's curve: level = (raw / max) ^ (1 / exponent), like `brightnessctl -e` "
                + "(1 to 10; 1: linear; brightnessctl's is 4). External monitors and the keyboard light are "
                + "always linear."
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
