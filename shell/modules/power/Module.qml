// Power: the session's actions (lock, sleep, restart, shut down, log out) and
// the power profile of power-profiles-daemon (Power.qml) as a panel with a
// dock icon. The battery stays the core's (services/Battery.qml): the bar
// reads it.
import QtQuick

import qs.registry

ModuleSpec {
    name: "power"
    deps: ["systemd"]
    settings: [
        Key {
            key: "power.enable"
            value: true
            label: "Power"
            doc: "the Power panel and its dock icon: the session's actions and the power profile of "
                + "power-profiles-daemon (not asked while off). `false` turns it off; the bar's battery "
                + "stays."
        }
    ]
    panels: [
        PanelSpec {
            name: "power"
            title: "Power"
            icon: "power"
            group: "system"
            order: 20
            view: Qt.resolvedUrl("PowerView.qml")
        }
    ]
}
