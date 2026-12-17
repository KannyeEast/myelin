// A module whose panels clash: a name another module's panel has, a mode's
// name, and one name declared twice; and whose bar parts clash the same
// way: a name another module's part has, one declared twice (the flake
// check modules-bad)
import QtQuick
import qs.registry

ModuleSpec {
    name: "probe3"
    panels: [
        PanelSpec {
            name: "shared"
            view: Qt.resolvedUrl("ThreeView.qml")
        },
        PanelSpec {
            name: "bar"
            view: Qt.resolvedUrl("ThreeView.qml")
        },
        PanelSpec {
            name: "twice"
            view: Qt.resolvedUrl("ThreeView.qml")
        },
        PanelSpec {
            name: "twice"
            view: Qt.resolvedUrl("ThreeView.qml")
        }
    ]
    barParts: [
        BarPartSpec {
            name: "shared"
            part: Qt.resolvedUrl("ThreeView.qml")
        },
        BarPartSpec {
            name: "twice"
            part: Qt.resolvedUrl("ThreeView.qml")
        },
        BarPartSpec {
            name: "twice"
            part: Qt.resolvedUrl("ThreeView.qml")
        }
    ]
}
