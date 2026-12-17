pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.island
import qs.controls
import qs.patterns
import qs.services
import qs.theme
import qs.widgets

// VPN: the connection's state with its switch, then each source (Vpn.qml):
// its note, its kill switch and its list (servers, profiles, exit nodes).
// One source: the header's switch is its own and its list has the list's
// title. Several: a section per source with its switch on the section's
// line. No source: what the panel looks for.
PanelView {
    id: root

    readonly property var sources: Vpn.sources
    readonly property bool single: sources.length === 1
    readonly property var only: single ? sources[0] : null
    // The lists split the room the rest leaves
    readonly property int lists: sources.filter(s => s.rows.length > 0).length
    readonly property real listRoom: lists === 0 ? 0 : Math.floor((Theme.panelMaxHeight - 2 * padding - header.implicitHeight - blocks.fixedHeight) / lists)

    // The dock's shield: green while connected, never red
    dockLive: ({
            color: Vpn.connected ? Theme.good : Theme.inkMuted
        })

    Binding {
        target: Vpn
        property: "viewing"
        value: root.active
    }

    RowLayout {
        id: header

        Layout.fillWidth: true
        Layout.leftMargin: Theme.gap
        Layout.rightMargin: Theme.gap

        TitleBlock {
            title: Vpn.title
            subtitle: Vpn.subtitle
            titleSize: Theme.titleFontSize
        }

        Switch {
            visible: root.only !== null && root.only.canToggle
            enabled: root.only !== null && !root.only.busy
            name: "VPN"
            checked: root.only !== null && root.only.connected
            onToggled: Vpn.toggle(root.only.kind, !checked)
        }
    }

    EmptyState {
        visible: root.sources.length === 0
        text: "No VPN found"
        reason: Vpn.findable
    }

    ColumnLayout {
        id: blocks

        // The blocks made (a binding over itemAt() misses later ones)
        property var made: []
        // The height of everything but the lists
        readonly property real fixedHeight: made.reduce((h, b) => h + b.fixedHeight + spacing, 0)

        Layout.fillWidth: true
        visible: root.sources.length > 0
        spacing: Theme.panelGap

        Repeater {
            model: ScriptModel {
                values: root.sources.map(s => s.kind)
            }
            onItemAdded: (index, item) => blocks.made = blocks.made.concat([item])
            onItemRemoved: (index, item) => blocks.made = blocks.made.filter(b => b !== item)

            SourceBlock {}
        }
    }

    // One source: its section (several sources), note, kill switch, list
    component SourceBlock: ColumnLayout {
        id: block

        required property string modelData
        readonly property var src: root.sources.find(s => s.kind === modelData) ?? null
        readonly property bool hasRows: src !== null && src.rows.length > 0
        readonly property real fixedHeight: upper.implicitHeight + (hasRows ? spacing : 0)

        Layout.fillWidth: true
        spacing: 0

        ColumnLayout {
            id: upper

            Layout.fillWidth: true
            spacing: Theme.gapSmall

            Section {
                visible: !root.single
                first: true
                title: block.src?.title ?? ""

                trailing: Switch {
                    visible: block.src !== null && block.src.canToggle
                    enabled: block.src !== null && !block.src.busy
                    name: block.src?.title ?? ""
                    checked: block.src !== null && block.src.connected
                    onToggled: Vpn.toggle(block.modelData, !checked)
                }
            }

            // What is wrong or going on (a missing command, no status, a
            // failed action), and a command that helps
            ColumnLayout {
                Layout.fillWidth: true
                Layout.leftMargin: Theme.gap
                Layout.rightMargin: Theme.gap
                visible: block.src !== null && (block.src.note !== "" || block.src.hint !== "" || block.src.canLogin)
                spacing: Theme.gapTight

                Label {
                    Layout.fillWidth: true
                    visible: text !== ""
                    text: block.src?.note ?? ""
                    textFormat: Text.PlainText
                    color: block.src !== null && block.src.noteBad ? Theme.bad : Theme.inkDim
                    font.pixelSize: Theme.smallFontSize
                    wrapMode: Text.Wrap
                }

                Label {
                    Layout.fillWidth: true
                    visible: text !== ""
                    text: block.src?.hint ?? ""
                    textFormat: Text.PlainText
                    color: Theme.inkDim
                    font.family: Theme.monoFont
                    font.pixelSize: Theme.smallFontSize
                    wrapMode: Text.WrapAnywhere
                }

                Button {
                    visible: block.src !== null && block.src.canLogin
                    enabled: block.src !== null && !block.src.busy
                    kind: "primary"
                    text: block.src?.loginText ?? ""
                    onClicked: Vpn.login(block.modelData)
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: Theme.gap
                Layout.rightMargin: Theme.gap
                visible: block.src !== null && block.src.killSwitch !== null

                Label {
                    Layout.fillWidth: true
                    text: "Kill switch"
                }

                Switch {
                    name: "Kill switch"
                    enabled: block.src !== null && !block.src.busy
                    checked: block.src !== null && block.src.killSwitch === true
                    onToggled: Vpn.setKillSwitch(block.modelData, !checked)
                }
            }

            Label {
                Layout.fillWidth: true
                Layout.leftMargin: Theme.gap
                visible: block.src !== null && !block.hasRows && block.src.emptyText !== ""
                text: block.src?.emptyText ?? ""
                color: Theme.inkDim
                font.pixelSize: Theme.smallFontSize
            }

            Section {
                visible: root.single && block.hasRows
                first: false
                title: block.src?.listTitle ?? ""
            }
        }

        ListBox {
            visible: block.hasRows
            values: block.src !== null ? block.src.rows.map(r => r.id) : []
            maxRows: Settings.valueAt("vpn.rows") ?? 0
            room: root.listRoom

            delegate: VpnRow {
                kind: block.modelData
            }
        }
    }

    // A row of a source's list: lit while current; a click picks it (a
    // server, an exit node), or its buttons under the pointer connect and
    // disconnect it (a profile)
    component VpnRow: ItemRow {
        id: vrow

        required property string modelData
        property string kind
        readonly property var src: root.sources.find(s => s.kind === kind) ?? null
        readonly property var r: Vpn.row(kind, modelData) ?? {
            name: "",
            detail: "",
            current: false,
            connecting: false,
            offline: false,
            error: false
        }

        width: ListView.view ? ListView.view.width : implicitWidth
        title: r.name
        selected: r.current
        onClicked: {
            if (src !== null && src.canPick && !r.current)
                Vpn.pick(kind, modelData);
        }

        lead: StatusDot {
            implicitWidth: Theme.statusDotSmall
            implicitHeight: Theme.statusDotSmall
            color: vrow.r.current ? Theme.accentInk : Theme.dotIdle
        }

        trailing: Label {
            text: vrow.r.detail
            textFormat: Text.PlainText
            color: vrow.r.error ? Theme.bad : vrow.r.offline ? Theme.warn : Theme.inkMuted
            font.pixelSize: Theme.smallFontSize
        }
    }
}
