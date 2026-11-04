import QtQuick
import QtQuick.Layouts

import qs.island
import qs.services
import qs.theme
import qs.widgets

// Network: connection toggles. VPN and Server rows open their states.
PanelView {
    spacing: 4

    ListRow {
        TitleBlock {
            title: "Wi-Fi"
            subtitle: Network.wifiEnabled ? Network.wifiNetwork + " · connected" : "Off"
        }

        ToggleSwitch {
            checked: Network.wifiEnabled
            onToggled: Network.setWifi(!Network.wifiEnabled)
        }
    }

    ListRow {
        TitleBlock {
            title: "Bluetooth"
            subtitle: !Network.bluetoothEnabled ? "Off" : Network.bluetoothDevice || "Not connected"
        }

        ToggleSwitch {
            checked: Network.bluetoothEnabled
            onToggled: Network.setBluetooth(!Network.bluetoothEnabled)
        }
    }

    ListRow {
        onClicked: IslandState.open("vpn", false)

        TitleBlock {
            title: "VPN"
            subtitle: Vpn.connected ? Vpn.location + " · connected" : "Disconnected"
        }

        StatusDot {
            color: Vpn.connected ? Theme.ok : Theme.textMuted
        }
    }

    ListRow {
        onClicked: IslandState.open("server", false)

        TitleBlock {
            title: "Server"
            subtitle: Server.name + (Server.reachable ? " · reachable" : " · unreachable")
        }

        StatusDot {
            color: Server.reachable ? Theme.ok : Theme.bad
        }
    }
}
