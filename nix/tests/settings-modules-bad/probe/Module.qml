// A module whose keys break each rule, for the flake check
// settings-modules-bad (each comment says which)
import QtQuick
import qs.registry

ModuleSpec {
    name: "probe"
    prefixes: ["probe", "outputs", "two words"]
    settings: [
        // Not a boolean: the derived probe.enable takes its place
        Key {
            key: "probe.enable"
            value: "yes"
        },
        // Outside its prefixes
        Key {
            key: "other.thing"
            value: 1
        },
        // Under a prefix the core owns (only the prefix is named)
        Key {
            key: "outputs.extra"
            value: 1
        },
        // A default its own rule refuses
        Key {
            key: "probe.count"
            value: 0
            min: 1
        },
        // Declared twice, and a key inside a key
        Key {
            key: "probe.size"
            value: 1
        },
        Key {
            key: "probe.size"
            value: 2
        },
        Key {
            key: "probe.size.inner"
            value: 1
        },
        // A set Settings doesn't know
        Key {
            key: "probe.list"
            value: ["a"]
            among: "colours"
        },
        // A default naming what its set doesn't have
        Key {
            key: "probe.views"
            value: ["tray", "ghost"]
            among: "views"
        },
        // An object default, and none
        Key {
            key: "probe.table"
            value: ({
                    a: 1
                })
        },
        Key {
            key: "probe.nothing"
        },
        // An old key replaced by no key
        Key {
            key: "probe.old"
            value: 0
            replacedBy: "probe.gone"
        },
        // Not one of its bar parts (its part's name is a core key's)
        Key {
            key: "bar.caption.x"
            value: 1
        },
        // No key path
        Key {
            key: "probe"
            value: 1
        }
    ]
    barParts: BarPartSpec {
        name: "caption"
        part: Qt.resolvedUrl("CaptionPart.qml")
    }
}
