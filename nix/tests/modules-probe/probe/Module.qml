// A module laid into the core alone (the package without its modules) for the
// flake check modules-probe: a panel (in the group connect, which the core
// alone leaves empty: between its find and listen views), a bar part (last in
// the right zone by default), a key and a runtime Scope with an IPC target
// (Main.qml).
import QtQuick

import qs.registry

ModuleSpec {
    name: "probe"
    settings: [
        Key {
            key: "probe.answer"
            value: "pong"
            doc: "What `probe ping` answers."
        }
    ]
    panels: [
        PanelSpec {
            name: "probe"
            title: "Probe"
            icon: "inbox"
            group: "connect"
            order: 25
            view: Qt.resolvedUrl("ProbeView.qml")
        }
    ]
    barParts: [
        BarPartSpec {
            name: "probe"
            zone: "right"
            order: 40
            part: Qt.resolvedUrl("ProbePart.qml")
        }
    ]
}
