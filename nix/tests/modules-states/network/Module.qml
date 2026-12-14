// A stand-in for a state of island.states' first version that is a module
// now (its name is on CoreSettings.statesV1), laid into the core alone for
// the flake checks modules-states*: a panel and a runtime Scope with an IPC
// target (Main.qml), so `island views` and `ipc show` tell whether it is on.
import QtQuick

import qs.registry

ModuleSpec {
    name: "network"
    panels: [
        PanelSpec {
            name: "network"
            title: "Network"
            icon: "wifi"
            group: "connect"
            order: 10
            view: Qt.resolvedUrl("NetworkView.qml")
        }
    ]
}
