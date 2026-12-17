// A module with a settings slice, laid into the package for the flake check
// settings-modules: its keys join the settings check's (a derived
// probe.enable, rules, an id list, an old key, a key of its bar part).
import QtQuick
import qs.registry

ModuleSpec {
    name: "probe"
    settings: [
        Key {
            key: "probe.interval"
            value: 30
            min: 5
            integer: true
            unit: "s"
            doc: "Seconds between two reads."
        },
        Key {
            key: "probe.mode"
            value: "fast"
            oneOf: ["fast", "slow"]
            doc: "How it reads."
        },
        Key {
            key: "probe.views"
            value: ["tray"]
            among: "views"
            doc: "The views it watches."
        },
        Key {
            key: "probe.minutes"
            value: 0
            min: 0
            integer: true
            replacedBy: "probe.interval"
            map: v => v * 60
            doc: "Old key: minutes between two reads."
        },
        Key {
            key: "bar.probe.dots"
            value: 3
            min: 1
            max: 9
            integer: true
            doc: "Dots its bar part shows."
        }
    ]
    barParts: BarPartSpec {
        name: "probe"
        zone: "right"
        part: Qt.resolvedUrl("ProbePart.qml")
    }
}
