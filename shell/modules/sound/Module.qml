// Sound: the default output's volume, the outputs and the apps playing
// audio (Audio.qml, PipeWire) as a panel with a dock icon, with the volume
// and output peeks.
import QtQuick

import qs.registry

ModuleSpec {
    name: "sound"
    settings: [
        Key {
            key: "sound.enable"
            value: true
            label: "Sound"
            doc: "the sound module (PipeWire): the sound panel and its dock icon, the volume and output "
                + "peeks. `false` turns it off."
        },
        Key {
            key: "sound.step"
            value: 5
            min: 1
            max: 50
            integer: true
            unit: "%"
            label: "Step"
            doc: "percent per scroll tick and per arrow key on the sound panel's sliders (1 to 50)."
        },
        Key {
            key: "sound.max"
            value: 100
            min: 100
            max: 150
            integer: true
            unit: "%"
            label: "Highest volume"
            doc: "the highest volume set from the shell, in percent (100 to 150): above 100 boosts the "
                + "output past its own full level; the sliders then mark 100 %."
        }
    ]
    panels: [
        PanelSpec {
            name: "sound"
            title: "Sound"
            icon: "volume2"
            group: "listen"
            order: 10
            view: Qt.resolvedUrl("SoundView.qml")
        }
    ]
    peeks: [
        // A volume key: { level, muted }
        PeekSpec {
            kind: "volume"
            shape: "level"
            rank: "level"
            opens: "sound"
            fullscreen: "level"
            present: d => ({
                    icon: d.muted === true ? "volumeX" : "volume2",
                    value: d.level,
                    muted: d.muted === true
                })
        },
        // The default output switched to another device: { name, headphones }
        PeekSpec {
            kind: "output"
            shape: "status"
            rank: "status"
            opens: "sound"
            fullscreen: "status"
            present: d => ({
                    icon: d.headphones ? "headphones" : "volume2",
                    text: d.name ?? "",
                    value: "now playing here"
                })
        }
    ]
}
