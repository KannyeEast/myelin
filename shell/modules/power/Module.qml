// Power: the session's actions (Awake, lock, sleep, restart, shut down, log
// out) and the power profile of power-profiles-daemon (Power.qml) as a panel
// with a dock icon, under the battery's line. The battery stays the core's
// (services/Battery.qml): the bar reads it.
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
            doc: "the Power panel and its dock icon: the battery's line, the session's actions and the "
                + "power profile of power-profiles-daemon (not asked while off). `false` turns it off; the "
                + "bar's battery stays."
        },
        Key {
            key: "power.actions"
            value: ["awake", "lock", "sleep", "restart", "shutdown", "logout"]
            label: "Actions"
            doc: "the panel's action tiles by name, in their order: `awake`, `lock`, `sleep`, `restart`, "
                + "`shutdown`, `logout` (the default names all six; leave a name out to drop its tile). An "
                + "unknown name is left out with a warning; `[]` leaves the panel without tiles. A name given twice "
                + "keeps its first place, with a warning."
        },
        Key {
            key: "power.confirm"
            value: "hold"
            oneOf: ["hold", "twice", "off"]
            label: "Confirm"
            doc: "how Restart, Shut down and Log out ask before they run (Awake, Lock and Sleep never "
                + "ask): `\"hold\"` runs once the pointer or Enter is held on the tile for 600 ms (the "
                + "label says Hold while a ring fills; letting go first or leaving the tile cancels), "
                + "`\"twice\"` turns the label into Again for 2 s and runs on a second click or Enter, "
                + "`\"off\"` runs on the first click."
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
