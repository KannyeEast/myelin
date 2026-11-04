pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.island
import qs.services
import qs.theme
import qs.widgets

// VPN: status, kill switch, server switcher.
PanelView {
    RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: 6
        Layout.rightMargin: 6

        TitleBlock {
            title: Vpn.connected ? "VPN connected" : "VPN disconnected"
            subtitle: Vpn.connected ? Vpn.location : "Pick a server to connect"
            titleSize: 13
        }

        ToggleSwitch {
            checked: Vpn.connected
            onToggled: Vpn.connected ? Vpn.disconnect() : Vpn.connect(Vpn.location)
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: 6
        Layout.rightMargin: 6

        Label {
            Layout.fillWidth: true
            text: "Kill switch"
            color: Theme.textDim
            font.pixelSize: Theme.smallFontSize
        }

        ToggleSwitch {
            checked: Vpn.killSwitch
            onToggled: Vpn.setKillSwitch(!Vpn.killSwitch)
        }
    }

    Hairline {}

    SectionLabel {
        Layout.leftMargin: 6
        text: "SWITCH SERVER"
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 2

        Repeater {
            model: Vpn.servers

            ListRow {
                id: row

                required property var modelData

                readonly property bool current: Vpn.connected && Vpn.location === modelData.name

                selected: current
                onClicked: Vpn.connect(modelData.name)

                StatusDot {
                    implicitWidth: 6
                    implicitHeight: 6
                    color: row.current ? Theme.accent : Theme.dotIdle
                }

                Label {
                    Layout.fillWidth: true
                    text: row.modelData.name
                }

                Label {
                    text: row.modelData.latency + (row.current ? " · current" : "")
                    color: Theme.textMuted
                    font.pixelSize: Theme.smallFontSize
                }
            }
        }
    }
}
