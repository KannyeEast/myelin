pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.island
import qs.services
import qs.theme
import qs.widgets

// Network: wired state, Wi-Fi and Bluetooth with their lists, VPN and Server
// rows that open their states. One list is open at a time and scrolls within
// what is left of the panel's height, so the panel always fits the surface.
PanelView {
    id: root

    // Which list is open: "wifi", "bluetooth" or ""
    property string section: "wifi"
    // SSID the password row asks for; empty while it is closed
    property string passwordFor: ""

    readonly property bool showWifi: Network.wifiDevice !== null
    readonly property bool wifiListOpen: showWifi && Network.wifiEnabled && section === "wifi"
    // Without Wi-Fi, Bluetooth's list is the one open by default
    readonly property bool btListOpen: Bluez.available && Bluez.enabled && (section === "bluetooth" || section === "wifi" && !showWifi)
    readonly property bool passwordOpen: wifiListOpen && passwordFor !== ""

    // Height for the open list: the panel's maximum less the rows shown
    // around it and one gap each
    readonly property real listRoom: {
        const rows = [[wiredRow, Network.hasWired], [wifiRow, showWifi], [passwordRow, passwordOpen], [btRow, Bluez.available], [vpnRow, true], [serverRow, true]];
        const used = rows.filter(r => r[1]).reduce((sum, r) => sum + r[0].implicitHeight + spacing, 0);
        return Theme.panelMaxHeight - 2 * padding - used;
    }

    // Four signal bars on the 16x16 icon grid, the first count of them
    function barsPath(count: int): string {
        return ["M2.5 13v-2.5", "M6.2 13v-5", "M9.8 13v-7.5", "M13.5 13v-10"].slice(0, count).join(" ");
    }

    function activate(n: var): void {
        if (n.connected || n.stateChanging || !Network.supported(n))
            return;
        if (Network.asksPassword(n)) {
            openPassword(n.name);
        } else {
            closePassword();
            Network.connect(n);
        }
    }

    function openPassword(name: string): void {
        password.text = "";
        passwordFor = name;
        password.forceActiveFocus();
    }

    // Also hands the keyboard back (wantsKeyboard follows the row)
    function closePassword(): void {
        password.text = "";
        passwordFor = "";
    }

    function submitPassword(): void {
        const n = Network.networkByName(passwordFor);
        if (!n || !Network.keyValid(n, password.text))
            return;
        Network.connectWithPassword(n, password.text);
        password.text = "";
    }

    // Small clickable text in a row. Rows are clickable too: the row checks
    // `hovered` so a click here doesn't also count as one on the row.
    component TextAction: Label {
        id: action

        readonly property bool hovered: actionHover.hovered

        signal clicked

        color: actionHover.hovered ? Theme.accent : Theme.textDim
        font.pixelSize: Theme.smallFontSize

        HoverHandler {
            id: actionHover
        }

        TapHandler {
            onTapped: action.clicked()
        }
    }

    spacing: 4
    wantsKeyboard: passwordOpen
    onActiveChanged: if (!active) closePassword()
    onWifiListOpenChanged: if (!wifiListOpen) closePassword()

    // Scan only while the list is on screen
    Binding {
        target: Network
        property: "scanWanted"
        value: root.active && root.wifiListOpen
    }

    Connections {
        target: Network

        function onActiveNameChanged(): void {
            if (Network.activeName !== "" && Network.activeName === root.passwordFor)
                root.closePassword();
        }
    }

    ListRow {
        id: wiredRow

        visible: Network.hasWired

        TitleBlock {
            title: "Wired"
            subtitle: Network.wiredConnected ? "Connected" : Network.wiredLink ? "Disconnected" : "No cable"
        }

        StatusDot {
            color: Network.wiredConnected ? Theme.ok : Theme.textMuted
        }
    }

    ListRow {
        id: wifiRow

        visible: root.showWifi
        onClicked: if (!wifiSwitchHover.hovered) root.section = root.wifiListOpen ? "" : "wifi"

        TitleBlock {
            title: "Wi-Fi"
            subtitle: !Network.wifiHardwareEnabled ? "Off (hardware switch)" : !Network.wifiEnabled ? "Off" : Network.activeName || "Not connected"
        }

        ToggleSwitch {
            checked: Network.wifiEnabled
            enabled: Network.wifiHardwareEnabled
            opacity: enabled ? 1 : 0.4
            onToggled: Network.setWifi(!Network.wifiEnabled)

            HoverHandler {
                id: wifiSwitchHover
            }
        }
    }

    Label {
        Layout.leftMargin: 10
        visible: root.wifiListOpen && Network.networks.length === 0
        text: "Scanning…"
        color: Theme.textMuted
        font.pixelSize: Theme.smallFontSize
    }

    ListView {
        id: wifiList

        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(contentHeight, root.listRoom)
        visible: root.wifiListOpen && Network.networks.length > 0
        clip: true
        spacing: 2
        boundsBehavior: Flickable.StopAtBounds

        model: ScriptModel {
            values: Network.networks
        }

        delegate: ListRow {
            id: net

            required property var modelData

            width: wifiList.width
            enabled: Network.supported(modelData)
            opacity: enabled ? 1 : 0.5
            selected: modelData.connected
            onClicked: if (!disconnectAction.hovered && !forgetAction.hovered) root.activate(modelData)

            // Live strength over the unlit bars
            Item {
                implicitWidth: 16
                implicitHeight: 16

                Icon {
                    path: root.barsPath(4)
                    color: Theme.dotIdle
                }

                Icon {
                    path: root.barsPath(Network.signalBars(net.modelData))
                    color: net.modelData.connected ? Theme.accent : Theme.text
                }
            }

            TitleBlock {
                title: net.modelData.name
                subtitle: Network.stateText(net.modelData)
            }

            Icon {
                visible: Network.secured(net.modelData)
                scale: 0.75
                path: "M5.5 7.5v-2a2.5 2.5 0 0 1 5 0v2 M4.5 7.5h7v5.5h-7z"
                color: Theme.textMuted
            }

            TextAction {
                id: disconnectAction

                visible: net.modelData.connected
                text: "Disconnect"
                onClicked: Network.disconnect(net.modelData)
            }

            TextAction {
                id: forgetAction

                visible: net.modelData.known
                text: "Forget"
                onClicked: Network.forget(net.modelData)
            }
        }
    }

    // Outside the list, so a re-sorted or re-created row can't take the field
    // (and what is typed) with it
    ColumnLayout {
        id: passwordRow

        Layout.fillWidth: true
        Layout.leftMargin: 10
        Layout.rightMargin: 10
        visible: root.passwordOpen
        spacing: 6

        Label {
            Layout.fillWidth: true
            text: "Password for " + root.passwordFor
            color: Theme.textDim
            font.pixelSize: Theme.smallFontSize
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            TextInput {
                id: password

                Layout.fillWidth: true
                echoMode: TextInput.Password
                color: Theme.text
                selectionColor: Theme.accent
                font.family: Theme.font
                font.pixelSize: 13
                clip: true

                Keys.onEscapePressed: root.closePassword()
                onAccepted: root.submitPassword()
            }

            Label {
                readonly property var target: Network.networkByName(root.passwordFor)

                visible: password.text !== "" && target !== null && !Network.keyValid(target, password.text)
                text: "8–63 characters"
                color: Theme.textMuted
                font.pixelSize: Theme.smallFontSize
            }
        }

        Hairline {}
    }

    ListRow {
        id: btRow

        visible: Bluez.available
        onClicked: if (!btSwitchHover.hovered && !searchAction.hovered) root.section = root.btListOpen ? "" : "bluetooth"

        TitleBlock {
            title: "Bluetooth"
            subtitle: Bluez.blocked ? "Blocked" : !Bluez.enabled ? "Off" : Bluez.connectedNames || "Not connected"
        }

        TextAction {
            id: searchAction

            visible: root.btListOpen
            text: Bluez.searching ? "Searching…" : "Search"
            onClicked: Bluez.search()
        }

        ToggleSwitch {
            checked: Bluez.enabled
            enabled: !Bluez.blocked
            opacity: enabled ? 1 : 0.4
            onToggled: Bluez.setEnabled(!Bluez.enabled)

            HoverHandler {
                id: btSwitchHover
            }
        }
    }

    Label {
        Layout.leftMargin: 10
        visible: root.btListOpen && Bluez.devices.length === 0
        text: "No devices"
        color: Theme.textMuted
        font.pixelSize: Theme.smallFontSize
    }

    ListView {
        id: btList

        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(contentHeight, root.listRoom)
        visible: root.btListOpen && Bluez.devices.length > 0
        clip: true
        spacing: 2
        boundsBehavior: Flickable.StopAtBounds

        model: ScriptModel {
            values: Bluez.devices
        }

        delegate: ListRow {
            id: device

            required property var modelData

            width: btList.width
            onClicked: Bluez.toggle(modelData)

            TitleBlock {
                title: device.modelData.name
                subtitle: Bluez.stateText(device.modelData)
            }

            Label {
                visible: device.modelData.batteryAvailable
                text: Math.round(device.modelData.battery * 100) + "%"
                color: Theme.textDim
                font.pixelSize: Theme.smallFontSize
            }

            StatusDot {
                color: device.modelData.connected ? Theme.ok : Theme.textMuted
            }
        }
    }

    ListRow {
        id: vpnRow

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
        id: serverRow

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
