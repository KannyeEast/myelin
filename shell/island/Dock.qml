import QtQuick

import qs.services
import qs.theme
import qs.widgets

// Status icons at the top of the drawer, right under the bar. A panel opens
// below it, so the icons stay put whatever state is open.
Item {
    id: root

    // A panel is open below: show the line between them
    property bool separated: false

    implicitWidth: icons.implicitWidth + 2 * Theme.dockPadding
    implicitHeight: Theme.dockHeight

    Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width
        height: 1
        color: Theme.hairline
        opacity: root.separated ? 1 : 0

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.fadeInDuration
            }
        }
    }

    Row {
        id: icons

        anchors.centerIn: parent
        spacing: Theme.dockIconSpacing

        DockIcon {
            mode: "sound"
            path: "M3 6.2v3.6h2.4L8.8 13V3L5.4 6.2H3z M11 5.6a3.4 3.4 0 0 1 0 4.8"
        }

        // Wi-Fi arcs while on Wi-Fi, a plug on wired only, struck-out arcs
        // offline; red when NetworkManager sees limited access or a portal
        DockIcon {
            readonly property bool wifi: Network.activeName !== ""
            readonly property bool connected: wifi || Network.wiredConnected || Network.online
            readonly property string arcs: "M1.8 6.4a9 9 0 0 1 12.4 0 M4.2 9a5.6 5.6 0 0 1 7.6 0 M6.6 11.6a2.2 2.2 0 0 1 2.8 0"

            mode: "network"
            path: !wifi && Network.wiredConnected ? "M5.5 2v3 M10.5 2v3 M3.5 5h9v2.5a4.5 4.5 0 0 1-9 0z M8 12v2.5" : connected ? arcs : arcs + " M2.5 2.5l11 11"
            color: Network.limited ? Theme.bad : connected ? Theme.textDim : Theme.textMuted
        }

        DockIcon {
            mode: "vpn"
            path: "M8 1.6l5.4 2v3.9c0 3.4-2.3 5.8-5.4 6.9-3.1-1.1-5.4-3.5-5.4-6.9V3.6z"
            color: Vpn.connected ? Theme.ok : Theme.textMuted
        }

        DockIcon {
            mode: "notifications"
            path: "M4 11V7a4 4 0 0 1 8 0v4l1.4 1.4H2.6z M6.6 14a1.5 1.5 0 0 0 2.8 0"
            count: Notifications.items.length
        }

        DockIcon {
            mode: "power"
            path: "M8 2v6 M4.6 4.4a5 5 0 1 0 6.8 0"
        }
    }
}
