// VPN: a connection's status, its kill switch and a server switcher, as a
// panel with a dock icon. Off by default. Vpn.qml is a mock (sample data).
import QtQuick

import qs.registry

ModuleSpec {
    name: "vpn"
    settings: [
        Key {
            key: "vpn.enable"
            value: false
            label: "VPN"
            doc: "the VPN state and its dock icon. Off by default: it shows sample data until its backend is "
                + "built."
        }
    ]
    panels: [
        PanelSpec {
            name: "vpn"
            title: "VPN"
            icon: "shield"
            group: "connect"
            order: 20
            view: Qt.resolvedUrl("VpnView.qml")
        }
    ]
}
