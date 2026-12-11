pragma ComponentBehavior: Bound

import QtQuick

import qs.services
import qs.theme
import qs.widgets

// Icons at the top of the drawer, right under the bar, one per state in the
// order of dock.items. A panel opens below it, so the icons stay put whatever
// state is open. A state that is off (island.states, vpn.enable,
// server.enable) has no icon.
Item {
    id: root

    // The icons by state
    readonly property var icons: ({
            launcher: launcherIcon,
            clipboard: clipboardIcon,
            wallpaper: wallpaperIcon,
            media: mediaIcon,
            sound: soundIcon,
            network: networkIcon,
            vpn: vpnIcon,
            server: serverIcon,
            notifications: notificationsIcon,
            power: powerIcon
        })

    // A panel is open below: show the line between them
    property bool separated: false

    implicitWidth: row.implicitWidth + 2 * Theme.dockPadding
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
        id: row

        anchors.centerIn: parent
        spacing: Theme.dockIconSpacing

        Repeater {
            model: Settings.dock.items.filter(m => IslandState.enabled(m))

            Loader {
                required property string modelData

                sourceComponent: root.icons[modelData]
            }
        }
    }

    Component {
        id: launcherIcon

        DockIcon {
            mode: "launcher"
            path: "M2.5 2.5h4v4h-4z M9.5 2.5h4v4h-4z M2.5 9.5h4v4h-4z M9.5 9.5h4v4h-4z"
        }
    }

    Component {
        id: clipboardIcon

        DockIcon {
            mode: "clipboard"
            path: "M5.5 3h-1a1 1 0 0 0-1 1v9.5a1 1 0 0 0 1 1h7a1 1 0 0 0 1-1V4a1 1 0 0 0-1-1h-1 M6 2h4v2.5H6z"
        }
    }

    Component {
        id: wallpaperIcon

        DockIcon {
            mode: "wallpaper"
            path: "M2.5 3.5h11v9h-11z M2.5 10.5l3.5-3.5 3 3 2-2 2.5 2.5"
        }
    }

    Component {
        id: mediaIcon

        DockIcon {
            mode: "media"
            path: "M6 12V3.5l7-1.5v8.5 M6 12a2 2 0 1 1-4 0a2 2 0 1 1 4 0z M13 10.5a2 2 0 1 1-4 0a2 2 0 1 1 4 0z"
        }
    }

    Component {
        id: soundIcon

        DockIcon {
            mode: "sound"
            path: "M3 6.2v3.6h2.4L8.8 13V3L5.4 6.2H3z M11 5.6a3.4 3.4 0 0 1 0 4.8"
        }
    }

    // Wi-Fi arcs while on Wi-Fi, a plug on wired only, struck-out arcs
    // offline; red when NetworkManager sees limited access or a portal
    Component {
        id: networkIcon

        DockIcon {
            readonly property bool wifi: Network.activeName !== ""
            readonly property bool connected: wifi || Network.wiredConnected || Network.online
            readonly property string arcs: "M1.8 6.4a9 9 0 0 1 12.4 0 M4.2 9a5.6 5.6 0 0 1 7.6 0 M6.6 11.6a2.2 2.2 0 0 1 2.8 0"

            mode: "network"
            path: !wifi && Network.wiredConnected ? "M5.5 2v3 M10.5 2v3 M3.5 5h9v2.5a4.5 4.5 0 0 1-9 0z M8 12v2.5" : connected ? arcs : arcs + " M2.5 2.5l11 11"
            color: Network.limited ? Theme.bad : connected ? Theme.textDim : Theme.textMuted
        }
    }

    Component {
        id: vpnIcon

        DockIcon {
            mode: "vpn"
            path: "M8 1.6l5.4 2v3.9c0 3.4-2.3 5.8-5.4 6.9-3.1-1.1-5.4-3.5-5.4-6.9V3.6z"
            color: Vpn.connected ? Theme.ok : Theme.textMuted
        }
    }

    Component {
        id: serverIcon

        DockIcon {
            mode: "server"
            path: "M2.5 3h11v4h-11z M2.5 9h11v4h-11z M4.5 5h2 M4.5 11h2"
            color: Server.reachable ? Theme.textDim : Theme.bad
        }
    }

    Component {
        id: notificationsIcon

        DockIcon {
            mode: "notifications"
            path: "M4 11V7a4 4 0 0 1 8 0v4l1.4 1.4H2.6z M6.6 14a1.5 1.5 0 0 0 2.8 0"
            count: Notifications.unread
        }
    }

    Component {
        id: powerIcon

        DockIcon {
            mode: "power"
            path: "M8 2v6 M4.6 4.4a5 5 0 1 0 6.8 0"
        }
    }
}
