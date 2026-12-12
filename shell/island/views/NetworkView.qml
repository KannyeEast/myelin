pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.island
import qs.services
import qs.theme
import qs.widgets

// Network: wired state, Wi-Fi and Bluetooth with their lists, VPN and Server
// rows that open their states (with vpn.enable, server.enable). One list is open at a time and scrolls within
// what is left of the panel's height, so the panel always fits the surface.
// A Bluetooth pairing request opens the Bluetooth part and shows its prompt
// under the list. Joining a new Enterprise or hidden network opens a form in
// place of the Wi-Fi list, and the other rows step aside while it is open.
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
    // The pairing prompt asks for a code to type here
    readonly property bool codeOpen: Bluez.requestKind === "passkey" || Bluez.requestKind === "pin"

    // The join form: open, and for "Other network…" (hidden, SSID typed) or
    // a scanned Enterprise network. Its values stay while the panel is
    // closed; Cancel and a successful join clear them.
    property bool joinOpen: false
    property bool joinOther: false
    property string joinSecurity: "psk"
    property string joinEap: "peap"
    property string joinPhase2: "mschapv2"
    property string joinCa: "system"
    // Why the last join failed; cleared by the next try
    property string joinMessage: ""
    readonly property bool formOpen: wifiListOpen && joinOpen
    // The VPN and Server rows; listRoom reserves their room by these too
    readonly property bool showVpn: Settings.vpn.enable && !formOpen
    readonly property bool showServer: Settings.server.enable && !formOpen
    readonly property var joinOptions: ({
            ssid: ssidField.text,
            hidden: joinOther,
            security: joinSecurity,
            password: joinPassword.text,
            eap: joinEap,
            phase2: joinPhase2,
            identity: userField.text,
            anonymousIdentity: anonField.text,
            ca: joinCa,
            caPath: caPathField.text,
            domain: domainField.text
        })
    readonly property string joinProblem: Network.joinProblem(joinOptions)
    readonly property bool joinReady: Network.canJoin && joinProblem === ""
    readonly property var phase2Labels: ({
            mschapv2: "MSCHAPv2",
            gtc: "GTC",
            pap: "PAP",
            mschap: "MSCHAP",
            chap: "CHAP"
        })

    // Height for the open list: the panel's maximum less the rows shown
    // around it and one gap each
    readonly property real listRoom: {
        const rows = [[wiredRow, Network.hasWired && !formOpen], [wifiRow, showWifi], [passwordRow, passwordOpen], [otherRow, otherRow.wanted], [btRow, Bluez.available && !formOpen], [pairRow, Bluez.requestKind !== ""], [vpnRow, showVpn], [serverRow, showServer]];
        const used = rows.filter(r => r[1]).reduce((sum, r) => sum + r[0].implicitHeight + spacing, 0);
        return Theme.panelMaxHeight - 2 * padding - used;
    }

    // Network.signalBars (1..4) as Wi-Fi arcs: the dot alone, then one, two,
    // three arcs
    function barsPath(count: int): string {
        return [Icons.wifiZero, Icons.wifiLow, Icons.wifiHigh, Icons.wifi][Math.max(1, Math.min(4, count)) - 1];
    }

    function activate(n: var): void {
        if (Network.joining(n) || n.connected || n.stateChanging || !Network.supported(n))
            return;
        if (Network.joinable(n)) {
            openJoin(n.name);
        } else if (Network.asksPassword(n)) {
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

    // name: a scanned Enterprise network, or "" for "Other network…"
    function openJoin(name: string): void {
        closePassword();
        resetJoin();
        joinOther = name === "";
        ssidField.text = name;
        joinSecurity = joinOther ? "psk" : "eap";
        joinOpen = true;
        (joinOther ? ssidField : userField).forceActiveFocus();
    }

    function resetJoin(): void {
        for (const field of [ssidField, joinPassword, userField, anonField, caPathField, domainField])
            field.text = "";
        joinEap = "peap";
        joinPhase2 = "mschapv2";
        joinCa = "system";
        joinMessage = "";
    }

    // Also stops a running join (its profile is deleted)
    function closeJoin(): void {
        Network.cancelJoin();
        resetJoin();
        joinOpen = false;
    }

    function submitJoin(): void {
        if (!joinReady)
            return;
        joinMessage = "";
        Network.join(joinOptions);
    }

    function joinFinished(ok: bool): void {
        if (ok) {
            resetJoin();
            joinOpen = false;
        } else {
            joinPassword.text = "";
            joinMessage = Network.joinError;
            if (formOpen && joinSecurity !== "open")
                joinPassword.forceActiveFocus();
        }
    }

    function pickEap(eap: string): void {
        joinEap = eap;
        if (!Network.phase2Methods[eap].includes(joinPhase2))
            joinPhase2 = Network.phase2Methods[eap][0];
    }

    function pairText(): string {
        const name = Bluez.requestName;
        switch (Bluez.requestKind) {
        case "confirm":
            return `${name}: does it show ${Bluez.requestCode}?`;
        case "displayPasskey":
            return `Type ${Bluez.requestCode} on ${name}, then Enter` + (Bluez.requestEntered > 0 ? ` · ${Bluez.requestEntered} typed` : "");
        case "displayPin":
            return `Type ${Bluez.requestCode} on ${name}, then Enter`;
        case "passkey":
            return `Code shown on ${name}`;
        case "pin":
            return `PIN for ${name}`;
        case "authorize":
            return `${name} wants to pair`;
        case "service":
            return `${name} wants to use a service`;
        }
        return "";
    }

    function codeValid(text: string): bool {
        // PIN: BlueZ counts bytes; printable ASCII keeps characters = bytes
        return Bluez.requestKind === "pin" ? /^[\x20-\x7e]{1,16}$/.test(text) : /^[0-9]{1,6}$/.test(text);
    }

    function showRequest(): void {
        if (Bluez.requestKind !== "")
            section = "bluetooth";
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

        color: actionHover.hovered ? Theme.accent : Theme.inkDim
        font.pixelSize: Theme.smallFontSize

        HoverHandler {
            id: actionHover
        }

        TapHandler {
            onTapped: action.clicked()
        }
    }

    // A form line: a label, then the row's own items
    component FormRow: RowLayout {
        id: formRow

        property string label

        Layout.fillWidth: true
        spacing: 10

        Label {
            Layout.preferredWidth: 96
            text: formRow.label
            color: Theme.inkDim
            font.pixelSize: Theme.smallFontSize
        }
    }

    // One of a few values, as a row of words; the chosen one is lit
    component Choice: RowLayout {
        id: choice

        // [{ value, label }]
        property var options: []
        property string value

        signal picked(string value)

        spacing: 14

        Repeater {
            model: choice.options

            TextAction {
                required property var modelData

                text: modelData.label
                color: choice.value === modelData.value ? Theme.accent : hovered ? Theme.ink : Theme.inkDim
                font.weight: choice.value === modelData.value ? Font.DemiBold : Font.Normal
                onClicked: if (!Network.joinBusy)
                    choice.picked(modelData.value)
            }
        }

        Item {
            Layout.fillWidth: true
        }
    }

    // A text field of the join form; read-only while the join runs
    component Field: TextInput {
        id: field

        // Shown while empty
        property string placeholder: ""

        Layout.fillWidth: true
        readOnly: Network.joinBusy
        activeFocusOnTab: true
        color: Theme.ink
        selectionColor: Theme.accent
        font.family: Theme.font
        font.pixelSize: 13
        clip: true

        Label {
            anchors.fill: parent
            visible: field.text === "" && field.placeholder !== ""
            text: field.placeholder
            color: Theme.inkMuted
            font.pixelSize: Theme.smallFontSize
            verticalAlignment: Text.AlignVCenter
        }
    }

    spacing: 4
    wantsKeyboard: passwordOpen || codeOpen || formOpen
    onActiveChanged: if (!active) closePassword()
    onWifiListOpenChanged: if (!wifiListOpen) closePassword()
    onCodeOpenChanged: {
        code.text = "";
        if (codeOpen)
            code.forceActiveFocus();
    }
    Component.onCompleted: showRequest()

    // Scan only while the list is on screen
    Binding {
        target: Network
        property: "scanWanted"
        value: root.active && root.wifiListOpen && !root.joinOpen
    }

    Connections {
        target: Bluez

        function onRequestKindChanged(): void {
            root.showRequest();
        }
    }

    Connections {
        target: Network

        function onActiveNameChanged(): void {
            if (Network.activeName !== "" && Network.activeName === root.passwordFor)
                root.closePassword();
        }

        function onJoinFinished(ok: bool): void {
            root.joinFinished(ok);
        }
    }

    ListRow {
        id: wiredRow

        visible: Network.hasWired && !root.formOpen

        TitleBlock {
            title: "Wired"
            subtitle: Network.wiredConnected ? "Connected" : Network.wiredLink ? "Disconnected" : "No cable"
        }

        StatusDot {
            color: Network.wiredConnected ? Theme.good : Theme.inkMuted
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
        visible: root.wifiListOpen && !root.joinOpen && Network.networks.length === 0
        text: "Scanning…"
        color: Theme.inkMuted
        font.pixelSize: Theme.smallFontSize
    }

    ListView {
        id: wifiList

        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(contentHeight, root.listRoom)
        visible: root.wifiListOpen && !root.joinOpen && Network.networks.length > 0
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

            // Live strength over the unlit arcs (Lucide's partial Wi-Fi icons
            // lie on the full one)
            Item {
                implicitWidth: 16
                implicitHeight: 16

                Icon {
                    path: Icons.wifi
                    color: Theme.dotIdle
                }

                Icon {
                    path: root.barsPath(Network.signalBars(net.modelData))
                    color: net.modelData.connected ? Theme.accent : Theme.ink
                }
            }

            TitleBlock {
                title: net.modelData.name
                subtitle: Network.stateText(net.modelData)
            }

            Icon {
                visible: Network.secured(net.modelData)
                scale: 0.75
                path: Icons.lock
                color: Theme.inkMuted
            }

            TextAction {
                id: disconnectAction

                visible: net.modelData.connected && !Network.joining(net.modelData)
                text: "Disconnect"
                onClicked: Network.disconnect(net.modelData)
            }

            TextAction {
                id: forgetAction

                visible: net.modelData.known && !Network.joining(net.modelData)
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
            color: Theme.inkDim
            font.pixelSize: Theme.smallFontSize
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            TextInput {
                id: password

                Layout.fillWidth: true
                echoMode: TextInput.Password
                color: Theme.ink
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
                color: Theme.inkMuted
                font.pixelSize: Theme.smallFontSize
            }
        }

        Hairline {}
    }

    // A hidden network, or one not in the list (yet)
    ListRow {
        id: otherRow

        readonly property bool wanted: root.wifiListOpen && !root.joinOpen && Network.nmcliAvailable

        visible: wanted
        onClicked: root.openJoin("")

        Label {
            Layout.fillWidth: true
            text: "Other network…"
            color: Theme.inkDim
        }
    }

    // The join form; scrolls if it outgrows the panel
    Flickable {
        id: joinScroll

        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(contentHeight, root.listRoom)
        visible: root.formOpen
        clip: true
        contentHeight: joinForm.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height

        ColumnLayout {
            id: joinForm

            readonly property bool eap: root.joinSecurity === "eap"

            x: 10
            width: joinScroll.width - 20
            spacing: 8

            Label {
                Layout.fillWidth: true
                text: root.joinOther ? "Other network" : "Join " + ssidField.text
                color: Theme.inkDim
                font.pixelSize: Theme.smallFontSize
            }

            FormRow {
                label: "SSID"
                visible: root.joinOther

                Field {
                    id: ssidField

                    Keys.onEscapePressed: root.closeJoin()
                    onAccepted: root.submitJoin()
                }
            }

            FormRow {
                label: "Security"
                visible: root.joinOther

                Choice {
                    options: [
                        {
                            value: "open",
                            label: "Open"
                        },
                        {
                            value: "psk",
                            label: "Personal"
                        },
                        {
                            value: "eap",
                            label: "Enterprise"
                        }
                    ]
                    value: root.joinSecurity
                    onPicked: value => root.joinSecurity = value
                }
            }

            FormRow {
                label: "Method"
                visible: joinForm.eap

                Choice {
                    options: [
                        {
                            value: "peap",
                            label: "PEAP"
                        },
                        {
                            value: "ttls",
                            label: "TTLS"
                        }
                    ]
                    value: root.joinEap
                    onPicked: value => root.pickEap(value)
                }
            }

            FormRow {
                label: "Inner auth"
                visible: joinForm.eap

                Choice {
                    options: Network.phase2Methods[root.joinEap].map(m => ({
                                value: m,
                                label: root.phase2Labels[m]
                            }))
                    value: root.joinPhase2
                    onPicked: value => root.joinPhase2 = value
                }
            }

            FormRow {
                label: "Username"
                visible: joinForm.eap

                Field {
                    id: userField

                    Keys.onEscapePressed: root.closeJoin()
                    onAccepted: root.submitJoin()
                }
            }

            FormRow {
                label: "Password"
                visible: root.joinSecurity !== "open"

                Field {
                    id: joinPassword

                    echoMode: TextInput.Password
                    Keys.onEscapePressed: root.closeJoin()
                    onAccepted: root.submitJoin()
                }
            }

            FormRow {
                label: "Certificate"
                visible: joinForm.eap

                Choice {
                    options: [
                        {
                            value: "system",
                            label: "System"
                        },
                        {
                            value: "file",
                            label: "File"
                        },
                        {
                            value: "none",
                            label: "None"
                        }
                    ]
                    value: root.joinCa
                    onPicked: value => root.joinCa = value
                }
            }

            FormRow {
                label: "CA file"
                visible: joinForm.eap && root.joinCa === "file"

                Field {
                    id: caPathField

                    placeholder: "/path/to/ca.pem"
                    Keys.onEscapePressed: root.closeJoin()
                    onAccepted: root.submitJoin()
                }
            }

            Label {
                Layout.fillWidth: true
                Layout.leftMargin: 106
                visible: joinForm.eap && root.joinCa === "none"
                text: "Server not verified"
                color: Theme.inkMuted
                font.pixelSize: Theme.smallFontSize
            }

            FormRow {
                label: "Domain"
                visible: joinForm.eap

                Field {
                    id: domainField

                    placeholder: "optional"
                    Keys.onEscapePressed: root.closeJoin()
                    onAccepted: root.submitJoin()
                }
            }

            FormRow {
                label: "Anonymous id"
                visible: joinForm.eap

                Field {
                    id: anonField

                    placeholder: "optional"
                    Keys.onEscapePressed: root.closeJoin()
                    onAccepted: root.submitJoin()
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 14

                // A failure, else what is still missing
                Label {
                    Layout.fillWidth: true
                    visible: !Network.joinBusy
                    text: root.joinMessage || (Network.nmcliAvailable ? root.joinProblem : "nmcli not found")
                    color: root.joinMessage !== "" ? Theme.bad : Theme.inkMuted
                    font.pixelSize: Theme.smallFontSize
                    wrapMode: Text.Wrap
                    maximumLineCount: 3
                }

                Item {
                    Layout.fillWidth: true
                    visible: Network.joinBusy
                }

                TextAction {
                    text: "Cancel"
                    onClicked: root.closeJoin()
                }

                TextAction {
                    text: Network.joinBusy ? "Connecting…" : "Connect"
                    opacity: root.joinReady || Network.joinBusy ? 1 : 0.4
                    onClicked: root.submitJoin()
                }
            }

            Hairline {}
        }
    }

    ListRow {
        id: btRow

        visible: Bluez.available && !root.formOpen
        onClicked: if (!btSwitchHover.hovered && !searchAction.hovered && !visibleAction.hovered) root.section = root.btListOpen ? "" : "bluetooth"

        TitleBlock {
            title: "Bluetooth"
            subtitle: Bluez.blocked ? "Blocked" : !Bluez.enabled ? "Off" : Bluez.connectedNames || "Not connected"
        }

        // Discoverable for a while, so a phone can find this machine and
        // pair from its side
        TextAction {
            id: visibleAction

            visible: root.btListOpen
            text: "Visible"
            color: hovered || Bluez.visible ? Theme.accent : Theme.inkDim
            onClicked: Bluez.setVisible(!Bluez.visible)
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
        color: Theme.inkMuted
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
            onClicked: if (!cancelAction.hovered && !forgetDeviceAction.hovered) Bluez.toggle(modelData)

            TitleBlock {
                title: device.modelData.name
                subtitle: Bluez.stateText(device.modelData)
            }

            Label {
                visible: device.modelData.batteryAvailable
                text: Math.round(device.modelData.battery * 100) + "%"
                color: Theme.inkDim
                font.pixelSize: Theme.smallFontSize
            }

            TextAction {
                id: cancelAction

                visible: Bluez.isPairing(device.modelData)
                text: "Cancel"
                onClicked: Bluez.cancelPairing(device.modelData)
            }

            TextAction {
                id: forgetDeviceAction

                visible: device.modelData.paired && !Bluez.isPairing(device.modelData)
                text: "Forget"
                onClicked: Bluez.forget(device.modelData)
            }

            StatusDot {
                color: device.modelData.connected ? Theme.good : Theme.inkMuted
            }
        }
    }

    // The open pairing request, outside the list like the password row (a
    // re-sorted row can't take the field with it), and shown with the list
    // closed too
    ColumnLayout {
        id: pairRow

        readonly property bool display: Bluez.requestKind.startsWith("display")

        Layout.fillWidth: true
        Layout.leftMargin: 10
        Layout.rightMargin: 10
        visible: Bluez.requestKind !== ""
        spacing: 6

        Label {
            Layout.fillWidth: true
            text: root.pairText()
            color: Theme.inkDim
            font.pixelSize: Theme.smallFontSize
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            TextInput {
                id: code

                Layout.fillWidth: true
                visible: root.codeOpen
                maximumLength: 16
                color: Theme.ink
                selectionColor: Theme.accent
                font.family: Theme.font
                font.pixelSize: 13
                clip: true

                Keys.onEscapePressed: Bluez.reject()
                onAccepted: Bluez.submit(text)
            }

            Label {
                visible: root.codeOpen && code.text !== "" && !root.codeValid(code.text)
                text: Bluez.requestKind === "pin" ? "1–16 characters" : "Up to 6 digits"
                color: Theme.inkMuted
                font.pixelSize: Theme.smallFontSize
            }

            Item {
                Layout.fillWidth: true
                visible: !root.codeOpen
            }

            TextAction {
                text: root.codeOpen || pairRow.display ? "Cancel" : "Reject"
                onClicked: Bluez.reject()
            }

            TextAction {
                visible: !pairRow.display
                text: root.codeOpen || Bluez.requestKind === "confirm" ? "Pair" : "Allow"
                onClicked: root.codeOpen ? Bluez.submit(code.text) : Bluez.accept()
            }
        }

        Hairline {}
    }

    ListRow {
        id: vpnRow

        visible: root.showVpn
        onClicked: IslandState.open("vpn", false)

        TitleBlock {
            title: "VPN"
            subtitle: Vpn.connected ? Vpn.location + " · connected" : "Disconnected"
        }

        StatusDot {
            color: Vpn.connected ? Theme.good : Theme.inkMuted
        }
    }

    ListRow {
        id: serverRow

        visible: root.showServer
        onClicked: IslandState.open("server", false)

        TitleBlock {
            title: "Server"
            subtitle: Server.name + (Server.reachable ? " · reachable" : " · unreachable")
        }

        StatusDot {
            color: Server.reachable ? Theme.good : Theme.bad
        }
    }
}
