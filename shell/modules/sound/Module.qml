// Sound: the default output's volume, the outputs and the apps playing
// audio (Audio.qml, PipeWire) as a panel with a dock icon, with the volume
// and output peeks. The panel also holds the display module's brightness
// sliders (needs).
import QtQuick

import qs.registry

ModuleSpec {
    name: "sound"
    needs: ["display"]
    settings: [
        Key {
            key: "sound.enable"
            value: true
            label: "Sound"
            doc: "the sound module (PipeWire): the sound panel and its dock icon, the volume and output "
                + "peeks. `false` turns it off, the brightness sliders with its panel."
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
