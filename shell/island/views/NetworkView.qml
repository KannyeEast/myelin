pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.controls
import qs.island
import qs.patterns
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

    // The dock's icon: Wi-Fi arcs while on Wi-Fi, a port on wired only,
    // struck-out arcs offline (muted, not red); red when NetworkManager sees
    // limited access or a portal
    dockLive: {
        const wifi = Network.activeName !== "";
        const connected = wifi || Network.wiredConnected || Network.online;
        return {
            path: !wifi && Network.wiredConnected ? Icons.ethernetPort : connected ? Icons.wifi : Icons.wifiOff,
            color: Network.limited ? Theme.bad : connected ? Theme.inkDim : Theme.inkMuted
        };
    }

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
    readonly property bool codeOpen: answers.entry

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
        passwordField.text = "";
        passwordFor = name;
        passwordField.forceActiveFocus();
    }

    // Also hands the keyboard back (wantsKeyboard follows the row)
    function closePassword(): void {
        passwordField.text = "";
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
        if (!n || !Network.keyValid(n, passwordField.text))
            return;
        Network.connectWithPassword(n, passwordField.text);
        passwordField.text = "";
    }

    // A form line: a label, then the row's own items
    component FormRow: RowLayout {
        id: formRow

        property string label

        Layout.fillWidth: true
        spacing: Theme.rowPadding

        Label {
            Layout.preferredWidth: Theme.formLabelWidth
            text: formRow.label
            color: Theme.inkDim
            font.pixelSize: Theme.smallFontSize
        }
    }

    // One of a few values of the join form ({ value, label }); a pick
    // while a join runs is ignored
    component Choice: Segmented {
        id: choice

        property var options: []
        property string value

        signal chosen(string value)

        model: options.map(o => o.label)
        current: options.findIndex(o => o.value === value)
        onPicked: index => {
            if (!Network.joinBusy)
                choice.chosen(choice.options[index].value);
        }
    }

    spacing: Theme.gapSmall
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

    ItemRow {
        id: wiredRow

        visible: Network.hasWired && !root.formOpen
        title: "Wired"
        subtitle: Network.wiredConnected ? "Connected" : Network.wiredLink ? "Disconnected" : "No cable"

        trailing: StatusDot {
            color: Network.wiredConnected ? Theme.good : Theme.inkMuted
        }
    }

    ItemRow {
        id: wifiRow

        visible: root.showWifi
        title: "Wi-Fi"
        subtitle: !Network.wifiHardwareEnabled ? "Off (hardware switch)" : !Network.wifiEnabled ? "Off" : Network.activeName || "Not connected"
        onClicked: root.section = root.wifiListOpen ? "" : "wifi"

        trailing: Switch {
            name: "Wi-Fi"
            checked: Network.wifiEnabled
            enabled: Network.wifiHardwareEnabled
            onToggled: Network.setWifi(!Network.wifiEnabled)
        }
    }

    EmptyState {
        visible: root.wifiListOpen && !root.joinOpen && Network.networks.length === 0
        text: "Scanning…"
    }

    ListView {
        id: wifiList

        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(contentHeight, root.listRoom)
        visible: root.wifiListOpen && !root.joinOpen && Network.networks.length > 0
        clip: true
        spacing: Theme.rowGap
        boundsBehavior: Flickable.StopAtBounds

        model: ScriptModel {
            values: Network.networks
        }

        ScrollFade {
            flick: wifiList
        }

        delegate: ItemRow {
            id: net

            required property var modelData

            width: wifiList.width
            // Unsupported (WEP, ...): dimmed, no clicks
            enabled: Network.supported(modelData)
            selected: modelData.connected
            title: modelData.name
            subtitle: Network.stateText(modelData)
            onClicked: root.activate(modelData)

            // Live strength over the unlit arcs (Lucide's partial Wi-Fi icons
            // lie on the full one)
            lead: Item {
                implicitWidth: Theme.iconSize
                implicitHeight: Theme.iconSize

                Icon {
                    path: Icons.wifi
                    color: Theme.dotIdle
                }

                Icon {
                    path: root.barsPath(Network.signalBars(net.modelData))
                    color: net.modelData.connected ? Theme.accentInk : Theme.ink
                }
            }

            tag: Icon {
                visible: Network.secured(net.modelData)
                implicitWidth: Theme.smallFontSize
                implicitHeight: Theme.smallFontSize
                path: Icons.lock
                color: Theme.inkMuted
            }

            actions: [
                Button {
                    visible: net.modelData.connected && !Network.joining(net.modelData)
                    text: "Disconnect"
                    onClicked: Network.disconnect(net.modelData)
                },
                Button {
                    visible: net.modelData.known && !Network.joining(net.modelData)
                    text: "Forget"
                    onClicked: Network.forget(net.modelData)
                }
            ]
        }
    }

    // Outside the list, so a re-sorted or re-created row can't take the field
    // (and what is typed) with it
    ColumnLayout {
        id: passwordRow

        Layout.fillWidth: true
        Layout.leftMargin: Theme.rowPadding
        Layout.rightMargin: Theme.rowPadding
        visible: root.passwordOpen
        spacing: Theme.gap

        Label {
            Layout.fillWidth: true
            text: "Password for " + root.passwordFor
            color: Theme.inkDim
            font.pixelSize: Theme.smallFontSize
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.rowPadding

            Field {
                id: passwordField

                password: true
                onAccepted: root.submitPassword()
                onCancelled: root.closePassword()
            }

            Label {
                readonly property var target: Network.networkByName(root.passwordFor)

                visible: passwordField.text !== "" && target !== null && !Network.keyValid(target, passwordField.text)
                text: "8–63 characters"
                color: Theme.inkMuted
                font.pixelSize: Theme.smallFontSize
            }
        }

        Hairline {}
    }

    // A hidden network, or one not in the list (yet)
    Button {
        id: otherRow

        readonly property bool wanted: root.wifiListOpen && !root.joinOpen && Network.nmcliAvailable

        visible: wanted
        icon: Icons.plus
        text: "Other network…"
        onClicked: root.openJoin("")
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

        ScrollFade {
            flick: joinScroll
        }

        ColumnLayout {
            id: joinForm

            readonly property bool eap: root.joinSecurity === "eap"

            x: Theme.rowPadding
            width: joinScroll.width - 2 * Theme.rowPadding
            spacing: Theme.gapMedium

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

                    readOnly: Network.joinBusy
                    onAccepted: root.submitJoin()
                    onCancelled: root.closeJoin()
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
                    onChosen: value => root.joinSecurity = value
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
                    onChosen: value => root.pickEap(value)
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
                    onChosen: value => root.joinPhase2 = value
                }
            }

            FormRow {
                label: "Username"
                visible: joinForm.eap

                Field {
                    id: userField

                    readOnly: Network.joinBusy
                    onAccepted: root.submitJoin()
                    onCancelled: root.closeJoin()
                }
            }

            FormRow {
                label: "Password"
                visible: root.joinSecurity !== "open"

                Field {
                    id: joinPassword

                    password: true
                    readOnly: Network.joinBusy
                    onAccepted: root.submitJoin()
                    onCancelled: root.closeJoin()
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
                    onChosen: value => root.joinCa = value
                }
            }

            FormRow {
                label: "CA file"
                visible: joinForm.eap && root.joinCa === "file"

                Field {
                    id: caPathField

                    placeholder: "/path/to/ca.pem"
                    readOnly: Network.joinBusy
                    onAccepted: root.submitJoin()
                    onCancelled: root.closeJoin()
                }
            }

            Label {
                Layout.fillWidth: true
                // Under the fields, past the labels
                Layout.leftMargin: Theme.formLabelWidth + Theme.rowPadding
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
                    readOnly: Network.joinBusy
                    onAccepted: root.submitJoin()
                    onCancelled: root.closeJoin()
                }
            }

            FormRow {
                label: "Anonymous id"
                visible: joinForm.eap

                Field {
                    id: anonField

                    placeholder: "optional"
                    readOnly: Network.joinBusy
                    onAccepted: root.submitJoin()
                    onCancelled: root.closeJoin()
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.gapWide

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

                Button {
                    text: "Cancel"
                    onClicked: root.closeJoin()
                }

                // Dimmed until the form is complete
                Button {
                    kind: "primary"
                    text: "Connect"
                    busy: Network.joinBusy
                    busyText: "Connecting…"
                    enabled: root.joinReady
                    onClicked: root.submitJoin()
                }
            }

            Hairline {}
        }
    }

    ItemRow {
        id: btRow

        visible: Bluez.available && !root.formOpen
        title: "Bluetooth"
        subtitle: Bluez.blocked ? "Blocked" : !Bluez.enabled ? "Off" : Bluez.connectedNames || "Not connected"
        onClicked: root.section = root.btListOpen ? "" : "bluetooth"

        trailing: [
            // Discoverable for a while, so a phone can find this machine and
            // pair from its side
            Label {
                visible: root.btListOpen
                text: "Visible"
                color: Theme.inkDim
                font.pixelSize: Theme.smallFontSize
            },
            Switch {
                visible: root.btListOpen
                name: "Visible"
                checked: Bluez.visible
                onToggled: Bluez.setVisible(!Bluez.visible)
            },
            Button {
                visible: root.btListOpen
                text: Bluez.searching ? "Searching…" : "Search"
                onClicked: Bluez.search()
            },
            Switch {
                name: "Bluetooth"
                checked: Bluez.enabled
                enabled: !Bluez.blocked
                onToggled: Bluez.setEnabled(!Bluez.enabled)
            }
        ]
    }

    EmptyState {
        visible: root.btListOpen && Bluez.devices.length === 0
        text: "No devices"
    }

    ListView {
        id: btList

        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(contentHeight, root.listRoom)
        visible: root.btListOpen && Bluez.devices.length > 0
        clip: true
        spacing: Theme.rowGap
        boundsBehavior: Flickable.StopAtBounds

        model: ScriptModel {
            values: Bluez.devices
        }

        ScrollFade {
            flick: btList
        }

        delegate: ItemRow {
            id: device

            required property var modelData

            width: btList.width
            title: modelData.name
            subtitle: Bluez.stateText(modelData)
            onClicked: Bluez.toggle(modelData)

            trailing: [
                Label {
                    visible: device.modelData.batteryAvailable
                    text: Math.round(device.modelData.battery * 100) + "%"
                    color: Theme.inkDim
                    tabular: true
                    font.pixelSize: Theme.smallFontSize
                },
                Button {
                    visible: Bluez.isPairing(device.modelData)
                    text: "Cancel"
                    onClicked: Bluez.cancelPairing(device.modelData)
                },
                StatusDot {
                    color: device.modelData.connected ? Theme.good : Theme.inkMuted
                }
            ]

            actions: Button {
                visible: device.modelData.paired && !Bluez.isPairing(device.modelData)
                text: "Forget"
                onClicked: Bluez.forget(device.modelData)
            }
        }
    }

    // The open pairing request, outside the list like the password row (a
    // re-sorted row can't take the field with it), and shown with the list
    // closed too
    ColumnLayout {
        id: pairRow

        Layout.fillWidth: true
        Layout.leftMargin: Theme.rowPadding
        Layout.rightMargin: Theme.rowPadding
        visible: Bluez.requestKind !== ""
        spacing: Theme.gap

        Label {
            Layout.fillWidth: true
            text: root.pairText()
            color: Theme.inkDim
            font.pixelSize: Theme.smallFontSize
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.rowPadding

            Field {
                id: code

                visible: root.codeOpen
                maximumLength: 16
                onAccepted: Bluez.submit(code.text)
                onCancelled: Bluez.reject()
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

            PairAnswers {
                id: answers

                typed: code.text
            }
        }

        Hairline {}
    }

    ItemRow {
        id: vpnRow

        visible: root.showVpn
        title: "VPN"
        subtitle: Vpn.connected ? Vpn.location + " · connected" : "Disconnected"
        onClicked: IslandState.open("vpn", false)

        trailing: StatusDot {
            color: Vpn.connected ? Theme.good : Theme.inkMuted
        }
    }

    ItemRow {
        id: serverRow

        visible: root.showServer
        title: "Server"
        subtitle: Server.name + (Server.reachable ? " · reachable" : " · unreachable")
        onClicked: IslandState.open("server", false)

        trailing: StatusDot {
            color: Server.reachable ? Theme.good : Theme.bad
        }
    }
}
