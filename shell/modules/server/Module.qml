// Server: a server's status and its services, read-only, as a panel with a
// dock icon. Off by default. Server.qml is a mock (sample data).
import QtQuick

import qs.registry

ModuleSpec {
    name: "server"
    settings: [
        Key {
            key: "server.enable"
            value: false
            label: "Server"
            doc: "the Server state and its dock icon. Off by default: it shows sample data until its backend "
                + "is built."
        }
    ]
    panels: [
        PanelSpec {
            name: "server"
            title: "Server"
            icon: "server"
            group: "connect"
            order: 30
            view: Qt.resolvedUrl("ServerView.qml")
        }
    ]
}
