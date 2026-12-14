pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.island
import qs.controls
import qs.patterns
import qs.services
import qs.theme
import qs.widgets

// VPN: status, kill switch, server switcher.
PanelView {
    // The dock's shield: green while connected
    dockLive: ({
            color: Vpn.connected ? Theme.good : Theme.inkMuted
        })

    RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: Theme.gap
        Layout.rightMargin: Theme.gap

        TitleBlock {
            title: Vpn.connected ? "VPN connected" : "VPN disconnected"
            subtitle: Vpn.connected ? Vpn.location : "Pick a server to connect"
            titleSize: Theme.titleFontSize
        }

        Switch {
            name: "VPN"
            checked: Vpn.connected
            onToggled: Vpn.connected ? Vpn.disconnect() : Vpn.connect(Vpn.location)
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: Theme.gap
        Layout.rightMargin: Theme.gap

        Label {
            Layout.fillWidth: true
            text: "Kill switch"
            color: Theme.inkDim
            font.pixelSize: Theme.smallFontSize
        }

        Switch {
            name: "Kill switch"
            checked: Vpn.killSwitch
            onToggled: Vpn.setKillSwitch(!Vpn.killSwitch)
        }
    }

    Hairline {}

    Section {
        first: true
        title: "Switch server"
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: Theme.rowGap

        Repeater {
            model: Vpn.servers

            ItemRow {
                id: row

                required property var modelData

                readonly property bool current: Vpn.connected && Vpn.location === modelData.name

                title: modelData.name
                selected: current
                onClicked: Vpn.connect(modelData.name)

                lead: StatusDot {
                    implicitWidth: Theme.statusDotSmall
                    implicitHeight: Theme.statusDotSmall
                    color: row.current ? Theme.accentInk : Theme.dotIdle
                }

                trailing: Label {
                    text: row.modelData.latency + (row.current ? " · current" : "")
                    color: Theme.inkMuted
                    font.pixelSize: Theme.smallFontSize
                }
            }
        }
    }
}
