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
            path: Icons.layoutGrid
        }
    }

    Component {
        id: clipboardIcon

        DockIcon {
            mode: "clipboard"
            path: Icons.clipboard
        }
    }

    Component {
        id: wallpaperIcon

        DockIcon {
            mode: "wallpaper"
            path: Icons.image
        }
    }

    Component {
        id: mediaIcon

        DockIcon {
            mode: "media"
            path: Icons.music
        }
    }

    Component {
        id: soundIcon

        DockIcon {
            mode: "sound"
            path: Audio.muted ? Icons.volumeX : Icons.volume2
        }
    }

    // Wi-Fi arcs while on Wi-Fi, a port on wired only, struck-out arcs
    // offline (muted, not red); red when NetworkManager sees limited access
    // or a portal
    Component {
        id: networkIcon

        DockIcon {
            readonly property bool wifi: Network.activeName !== ""
            readonly property bool connected: wifi || Network.wiredConnected || Network.online

            mode: "network"
            path: !wifi && Network.wiredConnected ? Icons.ethernetPort : connected ? Icons.wifi : Icons.wifiOff
            color: Network.limited ? Theme.bad : connected ? Theme.inkDim : Theme.inkMuted
        }
    }

    Component {
        id: vpnIcon

        DockIcon {
            mode: "vpn"
            path: Icons.shield
            color: Vpn.connected ? Theme.good : Theme.inkMuted
        }
    }

    Component {
        id: serverIcon

        DockIcon {
            mode: "server"
            path: Icons.server
            color: Server.reachable ? Theme.inkDim : Theme.bad
        }
    }

    Component {
        id: notificationsIcon

        DockIcon {
            mode: "notifications"
            path: Icons.bell
            count: Notifications.unread
        }
    }

    Component {
        id: powerIcon

        DockIcon {
            mode: "power"
            path: Icons.power
        }
    }
}
