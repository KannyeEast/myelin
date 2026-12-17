pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.island
import qs.patterns
import qs.theme
import qs.widgets

import "ServerModel.js" as ServerModel

// Server: read-only status of the servers in server.sources. Each server:
// its name, the line of its numbers (server.metrics; dimmed while they are
// stale) and a note, its state on the right (in bad while down, unreachable,
// refused or failing), then its services (a dot and running / stopped /
// pending / maintenance / unknown). One server shows as one block under a
// hairline; several follow each other with a hairline between them, all in
// one list that scrolls. Restart/reboot buttons are a separate decision.
PanelView {
    id: root

    // The dock's server: red while one is down or can't be read
    dockLive: ({
            color: Server.anyDown ? Theme.bad : Theme.inkDim
        })

    readonly property var servers: Server.servers
    readonly property bool single: servers.length === 1

    Binding {
        target: Server
        property: "viewing"
        value: root.active
    }

    EmptyState {
        visible: root.servers.length === 0
        text: "No servers"
        reason: "server.sources is empty"
    }

    ListBox {
        visible: root.servers.length > 0
        values: root.servers.map(s => s.name)
        room: Theme.panelMaxHeight - 2 * root.padding

        delegate: ServerBlock {}
    }

    // A server: its head row, then its services
    component ServerBlock: ColumnLayout {
        id: block

        required property string modelData
        required property int index
        readonly property var s: root.servers.find(x => x.name === modelData) ?? {
            name: modelData,
            state: "loading",
            note: "",
            services: [],
            stale: false
        }
        readonly property string line: [Server.summary(s), s.note ?? ""].filter(t => t !== "").join(" · ")

        width: ListView.view ? ListView.view.width : implicitWidth
        spacing: Theme.panelGap

        Hairline {
            visible: !root.single && block.index > 0
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: Theme.gap
            Layout.rightMargin: Theme.gap

            TitleBlock {
                title: block.s.name
                subtitle: block.line
                subtitleColor: block.s.stale ? Theme.inkMuted : Theme.inkDim
                titleSize: Theme.titleFontSize
            }

            Label {
                text: ServerModel.stateText(block.s.state)
                color: block.s.state === "ok" ? Theme.good : block.s.state === "loading" || block.s.state === "nodata" ? Theme.inkMuted : Theme.bad
                font.pixelSize: Theme.smallFontSize
                font.weight: Font.DemiBold
            }
        }

        Hairline {
            visible: root.single && block.s.services.length > 0
        }

        ColumnLayout {
            Layout.fillWidth: true
            visible: block.s.services.length > 0
            spacing: Theme.rowGap

            Repeater {
                model: block.s.services

                ItemRow {
                    id: row

                    required property var modelData

                    Layout.fillWidth: true
                    title: modelData.name

                    lead: StatusDot {
                        color: ({
                                up: Theme.good,
                                down: Theme.bad,
                                pending: Theme.warn,
                                maintenance: Theme.inkMuted
                            })[row.modelData.state] ?? Theme.dotIdle
                    }

                    trailing: Label {
                        text: ServerModel.serviceText(row.modelData.state)
                        color: Theme.inkMuted
                        font.pixelSize: Theme.smallFontSize
                    }
                }
            }
        }
    }
}
