pragma ComponentBehavior: Bound

import QtQuick

import qs.registry
import qs.services
import qs.theme
import qs.widgets

// Icons at the top of the drawer, right under the bar, one per state in the
// order of dock.items. A panel opens below it, so the icons stay put whatever
// state is open. A state that is off (island.states, vpn.enable,
// server.enable) has no icon. Each icon is its view's registry icon
// (shell/registry/Views.qml) unless `live` shows its state.
Item {
    id: root

    // The icons that show a state, by view id: a path, color or count in
    // place of the registry icon, the dim ink and no count.
    // Sound: struck out while muted. Network: Wi-Fi arcs while on Wi-Fi, a
    // port on wired only, struck-out arcs offline (muted, not red); red when
    // NetworkManager sees limited access or a portal. VPN: green while
    // connected. Server: red while unreachable. Notifications: the unread
    // count.
    readonly property var live: {
        const wifi = Network.activeName !== "";
        const connected = wifi || Network.wiredConnected || Network.online;
        return {
            sound: {
                path: Audio.muted ? Icons.volumeX : Icons.volume2
            },
            network: {
                path: !wifi && Network.wiredConnected ? Icons.ethernetPort : connected ? Icons.wifi : Icons.wifiOff,
                color: Network.limited ? Theme.bad : connected ? Theme.inkDim : Theme.inkMuted
            },
            vpn: {
                color: Vpn.connected ? Theme.good : Theme.inkMuted
            },
            server: {
                color: Server.reachable ? Theme.inkDim : Theme.bad
            },
            notifications: {
                count: Notifications.unread
            }
        };
    }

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

            DockIcon {
                required property string modelData
                readonly property var shows: root.live[modelData] ?? {}

                mode: modelData
                path: shows.path ?? Icons[Views.byId(modelData)?.icon] ?? ""
                color: shows.color ?? Theme.inkDim
                count: shows.count ?? 0
            }
        }
    }
}
