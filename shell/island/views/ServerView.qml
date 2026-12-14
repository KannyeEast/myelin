pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.island
import qs.patterns
import qs.services
import qs.theme
import qs.widgets

// Server: read-only server status. Restart/reboot buttons are a separate decision.
PanelView {
    // The dock's server: red while unreachable
    dockLive: ({
            color: Server.reachable ? Theme.inkDim : Theme.bad
        })

    RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: Theme.gap
        Layout.rightMargin: Theme.gap

        TitleBlock {
            title: Server.name
            subtitle: "Up " + Server.uptime + " · CPU " + Server.cpu + "% · Disk " + Server.disk + "%"
            titleSize: Theme.titleFontSize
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
        spacing: Theme.rowGap

        Repeater {
            model: Server.services

            ItemRow {
                id: row

                required property var modelData

                title: modelData.name

                lead: StatusDot {
                    color: row.modelData.running ? Theme.good : Theme.bad
                }

                trailing: Label {
                    text: row.modelData.running ? "running" : "stopped"
                    color: Theme.inkMuted
                    font.pixelSize: Theme.smallFontSize
                }
            }
        }
    }
}
