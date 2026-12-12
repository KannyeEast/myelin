pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.island
import qs.services
import qs.theme
import qs.widgets

// Server: read-only server status. Restart/reboot buttons are a separate decision.
PanelView {
    RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: 6
        Layout.rightMargin: 6

        TitleBlock {
            title: Server.name
            subtitle: "Up " + Server.uptime + " · CPU " + Server.cpu + "% · Disk " + Server.disk + "%"
            titleSize: 13
        }

        Label {
            text: Server.reachable ? "reachable" : "unreachable"
            color: Server.reachable ? Theme.good : Theme.bad
            font.pixelSize: Theme.smallFontSize
            font.weight: Font.DemiBold
        }
    }

    Hairline {}

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 2

        Repeater {
            model: Server.services

            ListRow {
                id: row

                required property var modelData

                StatusDot {
                    color: row.modelData.running ? Theme.good : Theme.bad
                }

                Label {
                    Layout.fillWidth: true
                    text: row.modelData.name
                }

                Label {
                    text: row.modelData.running ? "running" : "stopped"
                    color: Theme.inkMuted
                    font.pixelSize: Theme.smallFontSize
                }
            }
        }
    }
}
