pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Notifications

import qs.controls
import qs.island
import qs.lib
import qs.patterns
import qs.services
import qs.theme
import qs.widgets

import "PairKinds.js" as PairKinds

// Network: a Wired row while there is a wired device, then Wi-Fi and
// Bluetooth as tabs, each with its radio's switch and its list (radios
// only: other connections are modules with their own panels). Each tab's
// list shows `network.rows` rows, then scrolls (3.5: the fourth row half
// shown and faded, a hint that there is more); every row in both lists is
// two lines high, so two rows make the same panel in either tab. With
// fewer rows, none or the radio off the list keeps that height
// (`network.rowsFixed`), so what is under it never moves; an open card
// grows the Wi-Fi list to show its row and the card (no fade at the
// list's edges meanwhile), and a focused field of a form scrolls into
// view. The panel's height limit caps it all, so
// the panel always fits the surface. A tab shows only with its device: no
// Bluetooth adapter (or bluetooth.enable off), no Bluetooth tab; no Wi-Fi
// device, no Wi-Fi tab. A Bluetooth pairing request opens the Bluetooth tab
// and shows its prompt at the top of the tab, the list pushed down: the
// open row's shape (the device's name and what it wants lit, a card under
// it) with the code to confirm or to type on the device (in the mono font,
// the digits typed there lit), or a Code field (a passkey takes digits
// only), and the answers.
//
// The Bluetooth tab lists the paired devices, then under Nearby the devices
// not paired that BlueZ knows ("Paired" labels the first part only then): each with its
// type's icon, its state (a device not paired: its type), battery and a
// green dot while connected; under the pointer Forget (a paired one) and
// Connect, or Disconnect. Under the list "Pair new device" searches, the adapter
// visible meanwhile ("Searching…"), and the Visible switch.
//
// One Wi-Fi row at a time opens, with a card under it: the connected
// network's details (local address, band and channel, speed; Forget and
// Disconnect), or the form that joins a new network (its key through
// Quickshell, 802.1X through nmcli, its optional fields shown with the
// rest; Browse… beside the CA file field picks it in a file chooser,
// CaPicker, while zenity is there). "Other network" opens the form for a
// hidden network at the list's end. The form is one item outside the
// rows, so a scan that re-sorts the list or drops its network keeps what
// is typed and the focus; the rows
// keep their order while a row is open or the pointer is on the list (a
// re-sort waits until both are gone), and a dropped network's row stays
// while it is open. A form keeps its values while Wi-Fi is off. Closing
// the panel closes the open card and forgets what was typed (the Code
// field's too), the lists back at the top; a join already running keeps
// its form until it ends, a failure meanwhile comes back as a low
// notification. With `network.keepForm` a form stays with its values
// while the panel is closed. The file chooser ends whenever the panel
// stops showing, network.keepForm or not, and when a pairing request
// comes; while it is open the panel lends it the keyboard (lendsKeyboard:
// the island steps aside), and a file picked after its field went (another
// tab shown) is dropped.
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

    // The tab picked: "wifi" or "bluetooth"
    property string section: "wifi"

    readonly property bool showWifi: Network.wifiDevice !== null
    // The Bluetooth part (its tab and the pairing prompt) shows while
    // bluetooth.enable; its tab needs an adapter
    readonly property bool bluetoothOn: Settings.isOn("bluetooth.enable")
    readonly property bool showBluetooth: bluetoothOn && Bluez.available
    // The pairing prompt shows (on the Bluetooth tab)
    readonly property bool pairOpen: tab === "bluetooth" && Bluez.requestKind !== ""
    // The tabs there are devices for, and the one shown: the picked one,
    // else the only one
    readonly property var tabs: [
        {
            id: "wifi",
            label: "Wi-Fi",
            icon: Icons.wifi,
            shown: showWifi
        },
        {
            id: "bluetooth",
            label: "Bluetooth",
            icon: Icons.bluetooth,
            shown: showBluetooth
        }
    ].filter(t => t.shown)
    readonly property string tab: showBluetooth && (section === "bluetooth" || !showWifi) ? "bluetooth" : showWifi ? "wifi" : ""
    // Why a radio is blocked (Wi-Fi's hardware switch, BlueZ's rfkill state)
    readonly property string blockedReason: "A hardware switch or rfkill turned it off"
    readonly property bool wifiBlocked: !Network.wifiHardwareEnabled
    readonly property bool wifiListOpen: tab === "wifi" && Network.wifiEnabled && !wifiBlocked
    readonly property bool btListOpen: tab === "bluetooth" && Bluez.enabled
    // The Bluetooth list's two parts, in Bluez.devices' order
    readonly property var pairedDevices: Bluez.devices.filter(d => d.paired)
    readonly property var nearbyDevices: Bluez.devices.filter(d => !d.paired)
    // BlueZ's device icon names (from its class or appearance) as a Lucide
    // icon and the type line of a device not paired; any other name gets
    // the Bluetooth glyph and no line
    readonly property var deviceTypes: ({
            "audio-headset": [Icons.headphones, "Headset"],
            "audio-headphones": [Icons.headphones, "Headphones"],
            "audio-card": [Icons.speaker, "Speaker"],
            "input-mouse": [Icons.mouse, "Mouse"],
            "input-keyboard": [Icons.keyboard, "Keyboard"],
            "input-gaming": [Icons.gamepad2, "Game controller"],
            "input-tablet": [Icons.tablet, "Tablet"],
            "phone": [Icons.smartphone, "Phone"],
            "computer": [Icons.laptop, "Computer"],
            "video-display": [Icons.monitor, "Display"],
            "multimedia-player": [Icons.music, "Media player"],
            "camera-photo": [Icons.camera, "Camera"],
            "camera-video": [Icons.camera, "Camera"],
            "printer": [Icons.printer, "Printer"]
        })
    // The pairing prompt asks for a code to type here
    readonly property bool codeOpen: pairOpen && PairKinds.entry.includes(Bluez.requestKind)

    // The open Wi-Fi row (a network's name); "" for none
    property string openFor: ""
    // What opened: "" (the connected network's details), "password" (a new
    // network's key, joined through Quickshell), "enterprise" (a new 802.1X
    // network) or "other" (a hidden network, no row); the last two join
    // through nmcli
    property string form: ""
    // The open network as it was when it opened: its row stays while a scan
    // has dropped it
    property var openSnapshot: null
    // The form's choices; joinSecurity only for "other"
    property string joinSecurity: "psk"
    property string joinEap: "peap"
    property string joinPhase2: "mschapv2"
    property string joinCa: "system"
    // Why the last nmcli join failed; cleared by the next try
    property string joinMessage: ""
    // The eye in the password field (the gallery sets it)
    property alias passwordShown: passwordField.revealed
    // The form's text fields (resetForm empties them, scrollOpen looks for
    // the focused one)
    readonly property var formFields: [ssidField, userField, passwordField, caPathField, domainField, anonField]

    // The card shows while the Wi-Fi list does; its values stay meanwhile
    readonly property bool cardOpen: wifiListOpen && (openFor !== "" || form === "other")
    readonly property bool formOpen: cardOpen && form !== ""
    readonly property bool needsNmcli: form === "enterprise" || form === "other"
    readonly property bool nmcliMissing: needsNmcli && !Network.nmcliAvailable
    // The open network as scanned (null while a scan has dropped it), and
    // the scanned one, else as it was
    readonly property var scannedNetwork: openFor === "" ? null : Network.networkByName(openFor)
    readonly property var openNetwork: scannedNetwork ?? openSnapshot
    readonly property string formSecurity: form === "password" ? "psk" : form === "enterprise" ? "eap" : form === "other" ? joinSecurity : ""
    // The form's parts that show: its fields (not without nmcli where it
    // needs it), the SSID, the 802.1X ones, the key, the CA file
    readonly property bool showFields: form !== "" && !nmcliMissing
    readonly property bool showSsid: showFields && form === "other"
    readonly property bool showEap: showFields && formSecurity === "eap"
    readonly property bool showPassword: showFields && formSecurity !== "open"
    readonly property bool showCaFile: showEap && joinCa === "file"
    // Connecting: Join hides, the fields are read-only, Cancel stays
    readonly property bool formBusy: form === "password" ? openNetwork !== null && (Network.joining(openNetwork) || openNetwork.stateChanging) : needsNmcli && Network.joinBusy
    readonly property var joinOptions: ({
            ssid: form === "other" ? ssidField.text : openFor,
            hidden: form === "other",
            security: formSecurity,
            password: passwordField.text,
            eap: joinEap,
            phase2: joinPhase2,
            identity: userField.text,
            anonymousIdentity: anonField.text,
            ca: joinCa,
            caPath: caPathField.text,
            domain: domainField.text
        })
    // Join waits until nothing is missing or wrong (a key's network: until a
    // scan finds it again)
    readonly property bool formReady: !formBusy && (form === "password" ? scannedNetwork !== null && Network.keyValid(scannedNetwork, passwordField.text) : Network.canJoin && !Network.joinMissing(joinOptions) && Network.joinProblem(joinOptions) === "")
    // The line left of the buttons: { text, bad } (bad: a failure, else a
    // warning); a refused key says so on the row instead
    readonly property var formHint: {
        if (nmcliMissing)
            return {
                text: "nmcli not found",
                bad: true
            };
        if (form === "password")
            return {
                text: scannedNetwork === null ? "Out of range" : Network.keyHint(scannedNetwork, passwordField.text),
                bad: false
            };
        if (joinMessage !== "")
            return {
                text: joinMessage,
                bad: true
            };
        const problem = Network.joinProblem(joinOptions);
        return {
            text: problem !== "" ? problem : formSecurity === "eap" && joinCa === "none" ? "Server not verified" : "",
            bad: false
        };
    }
    // The connected network's details that are known, as lines
    readonly property var detailLines: {
        const d = Network.details;
        const lines = [];
        if (d.address)
            lines.push({
                label: "Address",
                value: d.address
            });
        if (d.frequency > 0)
            lines.push({
                label: "Band",
                value: bandText(d.frequency) + (d.channel > 0 ? ` · channel ${d.channel}` : "")
            });
        if (d.rate > 0)
            lines.push({
                label: "Speed",
                value: Format.bitrate(d.rate)
            });
        return lines;
    }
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
        const rows = [[wired, wired.wanted], [header, header.wanted], [otherRow, otherRow.wanted], [btTools, btListOpen], [pairRow, pairOpen]];
        const used = rows.filter(r => r[1]).reduce((sum, r) => sum + r[0].implicitHeight + spacing, 0);
        return Theme.panelMaxHeight - 2 * padding - used;
    }
    // The height of network.rows rows (a fraction: part of the next one)
    // and the gaps between them; every row is rowHeightTall high
    readonly property real rowsRoom: {
        const n = Settings.valueAt("network.rows");
        return Math.floor(n * Theme.rowHeightTall + (Math.ceil(n) - 1) * Theme.rowGap);
    }
    // The lists keep rowsRoom with fewer rows (network.rowsFixed), else
    // shrink to their rows
    readonly property bool rowsFixed: Settings.isOn("network.rowsFixed")
    // A form stays with its values while the panel is closed
    readonly property bool keepForm: Settings.isOn("network.keepForm")
    // The fade at a list's cut edge: over the part of a row a fraction of
    // network.rows shows (what rowsRoom leaves past the whole rows), else
    // the usual one
    readonly property real fadeSize: Settings.valueAt("network.rows") % 1 === 0 ? Theme.scrollFade : rowsRoom - Math.floor(Settings.valueAt("network.rows")) * (Theme.rowHeightTall + Theme.rowGap)
    // The room an open card needs: its row (none for "Other network") and
    // the card; the Wi-Fi list grows to it
    readonly property real cardNeed: cardOpen ? card.implicitHeight + card.above : 0

    // A list's height: rowsRoom (or what an open card needs), at most its
    // rows' height unless fixed, at most what the panel leaves
    function listHeight(contentHeight: real, need: real): real {
        const room = Math.max(rowsRoom, need);
        return Math.min(listRoom, rowsFixed ? room : Math.min(contentHeight, room));
    }

    // An empty state's height while fixed: the list's, and the row of
    // controls under the list when that hides with it (the radio off), so
    // the panel keeps its height
    function emptyHeight(controls: Item, controlsShown: bool): real {
        return rowsFixed ? Math.min(listRoom, rowsRoom + (controlsShown ? 0 : spacing + controls.implicitHeight)) : -1;
    }

    // The rows keep the places they had while the pointer is on the list or
    // a row is open (new ones go last); the list re-sorts once both are gone
    property bool pointerOn: false
    property var heldOrder: []
    readonly property bool orderHeld: pointerOn || openFor !== ""
    readonly property var shownNetworks: {
        const list = Network.networks;
        if (!orderHeld)
            return list;
        const dropped = openFor !== "" && openSnapshot !== null && !list.some(n => n.name === openFor);
        return heldSort(dropped ? list.concat([openSnapshot]) : list);
    }
    // The open row's place, and where the card goes: after it, or after the
    // last row for "Other network"
    readonly property int openIndex: openFor === "" ? -1 : shownNetworks.findIndex(n => n.name === openFor)
    readonly property int cut: cardOpen && openIndex >= 0 ? openIndex + 1 : shownNetworks.length
    // The open row's height (its card's fill reaches up behind it)
    property real openRowHeight: 0
    // A card's buttons and hints: under its fields, past their labels
    // (FormRow)
    readonly property int formIndent: Theme.gapSmall + Theme.formLabelWidth + Theme.rowPadding

    function hold(): void {
        if (!orderHeld)
            heldOrder = shownNetworks.map(n => n.name);
    }

    function holdOrder(held: bool): void {
        if (held)
            hold();
        pointerOn = held;
    }

    function heldSort(list: var): var {
        const place = n => {
            const i = heldOrder.indexOf(n.name);
            return i < 0 ? heldOrder.length : i;
        };
        return list.map((n, i) => ({
                    n: n,
                    i: i
                })).sort((a, b) => place(a.n) - place(b.n) || a.i - b.i).map(e => e.n);
    }

    // Network.signalBars (1..4) as Wi-Fi arcs: the dot alone, then one, two,
    // three arcs
    function barsPath(count: int): string {
        return [Icons.wifiZero, Icons.wifiLow, Icons.wifiHigh, Icons.wifi][Math.max(1, Math.min(4, count)) - 1];
    }

    // A frequency in MHz as its band
    function bandText(mhz: int): string {
        return mhz < 3000 ? "2.4 GHz" : mhz < 5925 ? "5 GHz" : mhz < 7125 ? "6 GHz" : `${Math.round(mhz / 1000)} GHz`;
    }

    // An open row's second line: progress or a failure, else its security
    function openSubtitle(n: var): string {
        if (Network.joining(n) || n.connected || n.stateChanging || Network.failed(n))
            return Network.stateText(n);
        return Network.securityText(n) + (Network.enterprise(n) && Network.nmcliAvailable ? " · Enterprise" : "");
    }

    // Opens a row's card (name "" with kind "other": the hidden network's
    // form); what was typed in another one is dropped
    function openRow(name: string, kind: string): void {
        resetForm();
        hold();
        const n = Network.networkByName(name);
        openSnapshot = n ? {
            name: n.name,
            signalStrength: n.signalStrength,
            security: n.security,
            known: n.known,
            connected: false,
            stateChanging: false
        } : null;
        openFor = name;
        form = kind;
        Qt.callLater(focusForm);
        showOpen(true);
    }

    // Cancel, Esc, a second click on the details: also stops a running nmcli
    // join (its profile is deleted) and hands the keyboard back
    function closeRow(): void {
        if (needsNmcli)
            Network.cancelJoin();
        resetForm();
        openFor = "";
        form = "";
        openSnapshot = null;
    }

    function resetForm(): void {
        for (const field of formFields)
            field.text = "";
        joinSecurity = "psk";
        joinEap = "peap";
        joinPhase2 = "mschapv2";
        joinCa = "system";
        joinMessage = "";
    }

    // The panel closed (network.keepForm off): the Code field empties, the
    // Bluetooth list goes back to the top, the open card closes; a join
    // that runs keeps its form until it ends (failed() drops it then)
    function forget(): void {
        code.text = "";
        btList.contentY = 0;
        if (!locked())
            dropCard();
    }

    // Closes the open card and forgets what was typed, the Wi-Fi list back
    // at the top
    function dropCard(): void {
        closeRow();
        wifiList.contentY = 0;
    }

    // A form that is connecting keeps its row open: other rows wait
    function locked(): bool {
        return form !== "" && formBusy;
    }

    // The connected network's details open and close with a click on it
    function toggleDetails(name: string): void {
        if (openFor === name && form === "") {
            closeRow();
        } else if (!locked()) {
            openRow(name, "");
            Network.readDetails();
        }
    }

    function activate(n: var): void {
        if (locked() || Network.joining(n) || n.connected || n.stateChanging || !Network.supported(n))
            return;
        if (Network.joinable(n)) {
            openJoin(n.name);
        } else if (Network.asksPassword(n)) {
            openPassword(n.name);
        } else {
            if (form !== "")
                closeRow();
            Network.connect(n);
        }
    }

    function openPassword(name: string): void {
        openRow(name, "password");
    }

    // name: a scanned 802.1X network, or "" for "Other network"
    function openJoin(name: string): void {
        if (!locked())
            openRow(name, name === "" ? "other" : "enterprise");
    }

    // The caret in the first empty field; after a refused key or login the
    // password selected for retyping
    function focusForm(): void {
        if (!formOpen || nmcliMissing)
            return;
        const refused = form === "password" ? openNetwork !== null && Network.failed(openNetwork) : joinMessage !== "";
        if (refused && showPassword) {
            passwordField.selectAll();
            return;
        }
        // Shown or about to show (the panel may still be fading in)
        const fields = [[ssidField, showSsid], [userField, showEap], [passwordField, showPassword], [caPathField, showCaFile]].filter(f => f[1]).map(f => f[0]);
        const empty = fields.find(f => f.text === "") ?? fields[fields.length - 1];
        if (empty)
            empty.forceActiveFocus();
    }

    // Asks for the open row and its card (withCard: a card opened, or the
    // list or the card changed its height), then the focused field, to
    // show. The asks of one pass of the event loop make one scroll
    // (scrollOpen), with the sizes the layout settles on: where the list
    // stops depends on those sizes only, not on which ask came first or on
    // a size the layout had not applied yet.
    property bool cardAsked: false

    function showOpen(withCard: bool): void {
        cardAsked = cardAsked || withCard;
        Qt.callLater(scrollOpen);
    }

    function scrollOpen(): void {
        const withCard = cardAsked;
        cardAsked = false;
        if (!cardOpen)
            return;
        // The form's lines and the rows laid out now: the card's height and
        // place, and a field's line, as they will be drawn
        body.ensurePolished();
        rows.forceLayout();
        if (withCard)
            scrollTo(card.y - card.above, card.y + card.height);
        const field = formFields.find(f => f.activeFocus && f.visible);
        if (field) {
            // Tab through a form taller than the list: just enough that the
            // focused field's line shows
            const line = field.parent.mapToItem(rows, 0, 0);
            scrollTo(line.y - Theme.rowGap, line.y + field.parent.height + Theme.rowGap);
        }
    }

    // Scrolls the Wi-Fi list as little as it takes to show its content from
    // top to bottom (the top first where both don't fit). The list's height
    // is the one its layout gives it (it may not have applied it yet).
    function scrollTo(top: real, bottom: real): void {
        const height = wifiList.Layout.preferredHeight;
        let y = wifiList.contentY;
        if (bottom > y + height)
            y = bottom - height;
        if (top < y)
            y = top;
        wifiList.contentY = Math.max(0, Math.min(y, wifiList.contentHeight - height));
    }

    function submitForm(): void {
        if (!formReady)
            return;
        if (form === "password") {
            Network.connectWithPassword(scannedNetwork, passwordField.text);
        } else {
            joinMessage = "";
            Network.join(joinOptions);
        }
    }

    function joinFinished(ok: bool): void {
        if (!needsNmcli)
            return;
        if (ok) {
            closeRow();
            return;
        }
        joinMessage = Network.joinError;
        if (joinMessage !== "")
            failed(joinOptions.ssid, joinMessage);
    }

    // A join from the open form failed: the field selected, or with the
    // panel closed a low notification (Bus.notify: none without a
    // notifications provider) and the form closes (network.keepForm: it
    // stays)
    function failed(name: string, why: string): void {
        if (active) {
            focusForm();
            return;
        }
        Bus.notify({
            appName: "Network",
            icon: "network-wireless",
            summary: `Couldn't join ${name}`,
            body: why,
            urgency: NotificationUrgency.Low
        });
        if (!keepForm)
            dropCard();
    }

    function pickEap(eap: string): void {
        joinEap = eap;
        if (!Network.phase2Methods[eap].includes(joinPhase2))
            joinPhase2 = Network.phase2Methods[eap][0];
    }

    // Browse…: the chooser opens on the focused output (niri places a new
    // window there, at its first configure), so the focus goes to the
    // island's monitor first
    function browseCa(): void {
        Focus.island();
        picker.pick(caPathField.text);
    }

    // The pairing prompt's title: who asks, and for what
    function pairTitle(): string {
        const name = Bluez.requestName;
        switch (Bluez.requestKind) {
        case "confirm":
        case "authorize":
            return `${name} wants to pair`;
        case "displayPasskey":
        case "displayPin":
            return `Type on ${name}`;
        case "passkey":
        case "pin":
            return `Code for ${name}`;
        case "service":
            return `${name} wants to connect`;
        }
        return "";
    }

    // The code to confirm, or to type on the device (the digits typed there
    // lit, the rest dimmed); "" for none
    function pairCode(): string {
        const kind = Bluez.requestKind;
        if (kind !== "confirm" && !PairKinds.display.includes(kind))
            return "";
        return PairKinds.code(Bluez.requestCode, kind === "displayPasskey" ? Bluez.requestEntered : 0, Theme.ink, Markup.escaped);
    }

    function codeValid(text: string): bool {
        // PIN: BlueZ counts bytes; printable ASCII keeps characters = bytes
        return Bluez.requestKind === "pin" ? /^[\x20-\x7e]{1,16}$/.test(text) : /^[0-9]{1,6}$/.test(text);
    }

    // The Code field's keys: a passkey refuses anything typed but digits
    // (keys that edit or move, and shortcuts, go on)
    function codeKeys(event: var): bool {
        return Bluez.requestKind === "passkey" && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier)) && /[^\x00-\x1f\x7f0-9]/.test(event.text);
    }

    function showRequest(): void {
        if (bluetoothOn && Bluez.requestKind !== "")
            section = "bluetooth";
    }

    // A line of the card: a label, then the row's own items
    component FormRow: RowLayout {
        id: formRow

        property string label
        property color labelColor: Theme.inkDim

        Layout.fillWidth: true
        Layout.leftMargin: Theme.gapSmall
        Layout.rightMargin: Theme.gapSmall
        spacing: Theme.rowPadding

        Label {
            Layout.preferredWidth: Theme.formLabelWidth
            text: formRow.label
            color: formRow.labelColor
            font.pixelSize: Theme.smallFontSize
        }
    }

    // A text field of the form: boxed, read-only while connecting; Enter
    // joins once nothing is missing, Esc closes the form; focused, it
    // scrolls into view
    component FormField: Field {
        id: formField

        boxed: true
        readOnly: root.formBusy
        onAccepted: root.submitForm()
        onCancelled: root.closeRow()
        onActiveFocusChanged: {
            if (formField.activeFocus)
                root.showOpen(false);
        }
    }

    // One of a few values of the form ({ value, label }); a pick while it
    // connects is ignored. Segmented, where the design draws a dropdown:
    // there is no dropdown control.
    component Choice: Segmented {
        id: choice

        property var options: []
        property string value

        signal chosen(string value)

        model: options.map(o => o.label)
        current: options.findIndex(o => o.value === value)
        onPicked: index => {
            if (!root.formBusy)
                choice.chosen(choice.options[index].value);
        }
    }

    // A part of a list (`flick`, its rows at the top of its content), drawn
    // only while some of it is in the list's view (`middleIn`: its middle,
    // strictly above the bottom edge, so a row cut at its middle or above
    // by a fraction of network.rows has none): the software renderer draws icons
    // (Shapes) past the list's clip, and every row is made. Keeps its height
    // either way.
    component InView: Item {
        id: slot

        property Flickable flick: wifiList
        readonly property bool inView: y + height > flick.contentY && y < flick.contentY + flick.height
        readonly property bool middleIn: y + height / 2 >= flick.contentY && y + height / 2 < flick.contentY + flick.height

        width: flick.width
        height: implicitHeight
    }

    // A Bluetooth device's row, lit while connected (its buttons only under
    // the pointer, so the battery and the dot show)
    component BtRow: InView {
        id: slot

        required property var modelData

        flick: btList
        implicitHeight: device.implicitHeight

        ItemRow {
            id: device

            readonly property var d: slot.modelData
            readonly property bool busy: Bluez.busy(d)
            // [icon, type line]
            readonly property var type: root.deviceTypes[d.icon] ?? [Icons.bluetooth, ""]

            width: parent.width
            // Two lines high with one line too: as high as a Wi-Fi row
            implicitHeight: Theme.rowHeightTall
            visible: slot.inView
            selected: d.connected
            actionsOnSelect: false
            title: d.name
            subtitle: Bluez.stateText(d) || type[1]
            onClicked: Bluez.toggle(d)

            // A row cut by the list's edge past its middle has no icon
            lead: Icon {
                opacity: slot.middleIn ? 1 : 0
                path: device.type[0]
            }

            trailing: [
                Label {
                    visible: device.d.batteryAvailable
                    text: Format.percent(device.d.battery)
                    color: Theme.inkDim
                    tabular: true
                    font.pixelSize: Theme.smallFontSize
                },
                Button {
                    visible: Bluez.isPairing(device.d)
                    text: "Cancel"
                    onClicked: Bluez.cancelPairing(device.d)
                },
                StatusDot {
                    visible: device.d.connected
                    color: Theme.good
                }
            ]

            actions: [
                Button {
                    visible: device.d.paired && !Bluez.isPairing(device.d)
                    text: "Forget"
                    onClicked: Bluez.forget(device.d)
                },
                Button {
                    visible: !device.d.connected && !device.busy
                    text: "Connect"
                    onClicked: Bluez.toggle(device.d)
                },
                Button {
                    visible: device.d.connected && !device.busy
                    text: "Disconnect"
                    onClicked: Bluez.toggle(device.d)
                }
            ]
        }
    }

    // A Wi-Fi network's row; the open one lit, the connected one too while
    // no row is open
    component WifiRow: InView {
        id: slot

        required property var modelData

        implicitHeight: net.implicitHeight

        // The card's fill reaches up behind the open row
        Binding {
            target: net.open ? root : null
            property: "openRowHeight"
            value: slot.height
        }

        WifiItem {
            id: net

            modelData: slot.modelData
            visible: slot.inView
            iconsShown: slot.middleIn
        }
    }

    component WifiItem: ItemRow {
        id: net

        property var modelData
        // Its icons; a row cut by the list's edge past its middle (under the
        // fade) has none
        property bool iconsShown: true
        readonly property bool open: root.cardOpen && root.openFor === modelData.name
        readonly property bool busy: Network.joining(modelData) || modelData.stateChanging

        width: parent.width
        // Two lines high with one line too: every row of the lists is one
        // height
        implicitHeight: Theme.rowHeightTall
        // Unsupported (WEP, ...): dimmed, no clicks
        enabled: Network.supported(modelData)
        selected: open || modelData.connected && root.openFor === ""
        title: modelData.name
        subtitle: open ? root.openSubtitle(modelData) : Network.stateText(modelData)
        subtitleColor: Network.failed(modelData) ? Theme.bad : Theme.inkMuted
        // A click on the open row closes its details; a form closes with
        // Cancel or Esc only
        onClicked: {
            if (open) {
                if (root.form === "")
                    root.closeRow();
            } else if (modelData.connected)
                root.toggleDetails(modelData.name);
            else
                root.activate(modelData);
        }

        // Live strength over the unlit arcs (Lucide's partial Wi-Fi icons
        // lie on the full one)
        lead: Item {
            implicitWidth: Theme.iconSize
            implicitHeight: Theme.iconSize
            // opacity, not visible: the row keeps its shape
            opacity: net.iconsShown ? 1 : 0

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
            opacity: net.iconsShown ? 1 : 0
            implicitWidth: Theme.smallFontSize
            implicitHeight: Theme.smallFontSize
            path: Icons.lock
            color: Theme.inkMuted
        }

        // Under the pointer: Forget (saved ones) and Connect; the connected
        // row has its buttons in its card
        actions: [
            Button {
                visible: net.modelData.known && !net.modelData.connected && !Network.joining(net.modelData) && !net.open
                text: "Forget"
                onClicked: Network.forget(net.modelData)
            },
            Button {
                visible: !net.modelData.connected && !net.busy && !net.open
                text: "Connect"
                onClicked: root.activate(net.modelData)
            }
        ]
    }

    spacing: Theme.gapSmall
    wantsKeyboard: formOpen || codeOpen
    // The chooser has the keyboard while it is open (the island steps aside)
    lendsKeyboard: picker.running
    // Closing the panel forgets what was typed (forget()); with
    // network.keepForm it closes only the details. Opening it with a
    // pairing request open (a click on its peek, a code to type) shows the
    // request's tab
    onActiveChanged: {
        // The panel gone: the chooser goes with it, whatever else stays
        if (!active)
            picker.stop();
        if (!active && !keepForm) {
            forget();
        } else if (!active && form === "") {
            closeRow();
        } else if (active) {
            // A join that ran on while the panel was closed has ended (its
            // form closed): the Wi-Fi list starts at the top too
            if (!keepForm && openFor === "" && form === "")
                wifiList.contentY = 0;
            showRequest();
            Qt.callLater(focusForm);
        }
    }
    // A form shown again (Wi-Fi back on, its tab picked again) gets the
    // keyboard's focus back
    onFormOpenChanged: {
        if (formOpen)
            Qt.callLater(focusForm);
    }
    // The Code field shown (a new request, its tab picked again) gets the
    // keyboard's focus
    onCodeOpenChanged: {
        if (codeOpen)
            Qt.callLater(code.forceActiveFocus);
    }
    Component.onCompleted: showRequest()

    // The CA file's chooser: the file picked goes into the field, which
    // takes the focus, while that field still shows (else the pick is
    // dropped: another tab or form took its place meanwhile, and its
    // focus stays); when it closes, the focus back on the island's monitor
    CaPicker {
        id: picker

        onPicked: path => {
            if (!root.formOpen || !root.showCaFile)
                return;
            caPathField.text = path;
            Qt.callLater(caPathField.forceActiveFocus);
        }
        onRunningChanged: {
            if (!running)
                Focus.island();
        }
    }

    // Scan while the panel is open, whichever tab or form shows
    Binding {
        target: Network
        property: "scanWanted"
        value: root.active
    }

    Connections {
        target: Bluez

        // A new request: its tab, an empty Code field; an open file chooser
        // ends, so the island shows the request
        function onRequestKindChanged(): void {
            if (Bluez.requestKind !== "")
                picker.stop();
            code.text = "";
            root.showRequest();
        }
    }

    Connections {
        target: Network

        // Joined: the key's form closes; the details close once their network
        // isn't connected any more. An nmcli form closes when its join ends
        // (joinFinished): NetworkManager reports the network connected before
        // the join's last step, and closeRow() would cancel the join and
        // delete its profile.
        function onActiveNameChanged(): void {
            if (root.openFor === "" || root.needsNmcli)
                return;
            if (root.form === "" ? Network.activeName !== root.openFor : Network.activeName === root.openFor)
                root.closeRow();
        }

        function onFailedNameChanged(): void {
            if (Network.failedName !== "" && Network.failedName === root.openFor && root.form === "password")
                root.failed(root.openFor, Network.stateText(root.openNetwork));
        }

        function onJoinFinished(ok: bool): void {
            root.joinFinished(ok);
        }
    }

    // The wired device, above the tabs; dimmed without a cable
    ColumnLayout {
        id: wired

        readonly property bool wanted: Network.hasWired

        Layout.fillWidth: true
        visible: wanted
        spacing: root.spacing

        ItemRow {
            title: "Wired"
            subtitle: Network.wiredConnected ? (Network.wiredSpeed > 0 ? "Connected · " + Format.bitrate(Network.wiredSpeed) : "Connected") : Network.wiredLink ? "Disconnected" : "No cable"
            muted: !Network.wiredLink

            lead: Icon {
                path: Icons.ethernetPort
                color: Network.wiredLink ? Theme.inkDim : Theme.inkMuted
            }
        }

        Hairline {}
    }

    // The tabs, then the shown radio's switch
    RowLayout {
        id: header

        readonly property bool wanted: root.tab !== ""
        readonly property bool wifi: root.tab === "wifi"

        Layout.fillWidth: true
        visible: wanted
        spacing: Theme.rowPadding

        Segmented {
            model: root.tabs.map(t => ({
                        label: t.label,
                        icon: t.icon
                    }))
            current: root.tabs.findIndex(t => t.id === root.tab)
            onPicked: index => root.section = root.tabs[index].id
        }

        Item {
            Layout.fillWidth: true
        }

        // Dimmed while the radio is blocked
        Switch {
            Layout.rightMargin: Theme.rowPadding
            name: header.wifi ? "Wi-Fi" : "Bluetooth"
            checked: header.wifi ? Network.wifiEnabled && !root.wifiBlocked : Bluez.enabled
            enabled: header.wifi ? !root.wifiBlocked : !Bluez.blocked
            onToggled: header.wifi ? Network.setWifi(!Network.wifiEnabled) : Bluez.setEnabled(!Bluez.enabled)
        }
    }

    // The open pairing request at the top of the Bluetooth tab, the list
    // under it: the request lit like an open row, its card under it with the
    // code or the Code field, then the answers. Outside the list like the
    // Wi-Fi form (a re-sorted row can't take the field with it).
    Rectangle {
        id: pairRow

        Layout.fillWidth: true
        implicitHeight: pairColumn.implicitHeight + Theme.rowPadding
        visible: root.pairOpen
        radius: Theme.openRowRadius
        color: Theme.openRow

        ColumnLayout {
            id: pairColumn

            width: parent.width
            spacing: 0

            // A service request names the service, when it is a known one
            ItemRow {
                selected: true
                title: root.pairTitle()
                subtitle: Bluez.requestKind === "service" ? PairKinds.serviceName(Bluez.requestUuid) : ""

                lead: Icon {
                    path: Icons.bluetooth
                    color: Theme.accentInk
                }
            }

            ColumnLayout {
                id: pairBody

                Layout.fillWidth: true
                Layout.leftMargin: Theme.gap
                Layout.rightMargin: Theme.gap
                Layout.topMargin: Theme.gapMedium
                spacing: Theme.gapMedium

                Label {
                    Layout.fillWidth: true
                    leftPadding: Theme.gap
                    visible: text !== ""
                    text: root.pairCode()
                    textFormat: Text.StyledText
                    // The digits still to type on the device dimmed
                    color: Bluez.requestKind === "displayPasskey" ? Theme.inkMuted : Theme.ink
                    mono: true
                    font.pixelSize: Theme.codeFontSize
                    font.letterSpacing: Theme.codeSpacing
                }

                FormRow {
                    label: "Code"
                    visible: root.codeOpen

                    Field {
                        id: code

                        boxed: true
                        maximumLength: Bluez.requestKind === "passkey" ? 6 : 16
                        keyFilter: event => root.codeKeys(event)
                        onAccepted: Bluez.submit(code.text)
                        onCancelled: Bluez.reject()
                    }
                }

                // What is wrong with the code; then the answers
                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: root.formIndent
                    Layout.rightMargin: Theme.gapSmall
                    spacing: Theme.gap

                    Label {
                        Layout.fillWidth: true
                        text: root.codeOpen && code.text !== "" && !root.codeValid(code.text) ? (Bluez.requestKind === "pin" ? "1–16 characters" : "Up to 6 digits") : ""
                        color: Theme.warn
                        font.pixelSize: Theme.smallFontSize
                    }

                    PairAnswers {
                        typed: code.text
                    }
                }
            }
        }
    }

    // Off, blocked, or nothing found yet (whatever card was open: it waits);
    // as high as the list while fixed
    EmptyState {
        Layout.preferredHeight: root.emptyHeight(otherRow, otherRow.wanted)
        visible: root.tab === "wifi" && (!root.wifiListOpen || root.shownNetworks.length === 0 && !root.cardOpen)
        text: root.wifiBlocked ? "Wi-Fi is blocked" : !Network.wifiEnabled ? "Wi-Fi is off" : "Scanning…"
        reason: root.wifiBlocked ? root.blockedReason : ""
    }

    // The rows up to the open one, its card, the rest; every row made (a
    // short list), so the card's place is always known
    Flickable {
        id: wifiList

        Layout.fillWidth: true
        Layout.preferredHeight: root.listHeight(contentHeight, root.cardNeed)
        visible: root.wifiListOpen && (root.shownNetworks.length > 0 || root.cardOpen)
        clip: true
        contentHeight: rows.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height
        // Grown for a card that just opened (or its form grew): the row and
        // the card, then the focused field, show
        onHeightChanged: root.showOpen(true)

        // None while a card is open: the open row's title and the card's
        // buttons are never dimmed
        ScrollFade {
            visible: !root.cardOpen
            flick: wifiList
            size: root.fadeSize
        }

        // Holds the order while the pointer is anywhere on the list (an
        // ancestor of the rows: their own hover still works)
        HoverHandler {
            onHoveredChanged: root.holdOrder(hovered)
        }

        Column {
            id: rows

            width: wifiList.width
            spacing: Theme.rowGap

            Repeater {
                model: ScriptModel {
                    values: root.shownNetworks.slice(0, root.cut)
                }

                delegate: WifiRow {}
            }

            // Under the rows, so its fill can reach up behind the open one
            InView {
                id: card

                readonly property bool underRow: root.openIndex >= 0 && root.form !== "other"
                // The open row and the gap above the card (its fill reaches
                // up behind them); none for "Other network"
                readonly property real above: underRow ? root.openRowHeight + rows.spacing : 0

                implicitHeight: body.implicitHeight + Theme.gapMedium + Theme.rowPadding
                visible: root.cardOpen
                z: -1
                // Grown or shrunk by a line: shown again
                onHeightChanged: root.showOpen(true)

                Rectangle {
                    visible: card.inView
                    y: -card.above
                    width: parent.width
                    height: parent.height - y
                    radius: Theme.openRowRadius
                    color: Theme.openRow
                }

                ColumnLayout {
                    id: body

                    x: Theme.gap
                    y: Theme.gapMedium
                    width: parent.width - 2 * Theme.gap
                    // opacity, not visible: a focused field keeps its focus
                    opacity: card.inView ? 1 : 0
                    spacing: Theme.gapMedium

                    Label {
                        Layout.leftMargin: Theme.gapSmall
                        visible: root.form === "other"
                        text: "Other network"
                    }

                    // The connected network's details
                    Repeater {
                        model: root.form === "" ? root.detailLines : []

                        delegate: FormRow {
                            id: line

                            required property var modelData

                            label: modelData.label
                            labelColor: Theme.inkMuted

                            Label {
                                Layout.fillWidth: true
                                text: line.modelData.value
                                color: Theme.inkDim
                                font.pixelSize: Theme.smallFontSize
                                elide: Text.ElideRight
                            }
                        }
                    }

                    FormRow {
                        label: "Name (SSID)"
                        visible: root.showSsid

                        FormField {
                            id: ssidField
                        }
                    }

                    FormRow {
                        label: "Security"
                        visible: root.showSsid

                        Choice {
                            options: [
                                {
                                    value: "open",
                                    label: "Open"
                                },
                                {
                                    value: "psk",
                                    label: "WPA2/3"
                                },
                                {
                                    value: "eap",
                                    label: "802.1X"
                                }
                            ]
                            value: root.joinSecurity
                            onChosen: value => root.joinSecurity = value
                        }
                    }

                    FormRow {
                        label: "Method"
                        visible: root.showEap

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
                        visible: root.showEap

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
                        visible: root.showEap

                        FormField {
                            id: userField
                        }
                    }

                    FormRow {
                        label: "Password"
                        visible: root.showPassword

                        FormField {
                            id: passwordField

                            password: true
                        }
                    }

                    FormRow {
                        label: "CA certificate"
                        visible: root.showEap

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
                        visible: root.showCaFile

                        FormField {
                            id: caPathField

                            placeholder: "/path/to/ca.pem"
                        }

                        Button {
                            visible: Network.pickerAvailable
                            enabled: !root.formBusy && !picker.running
                            text: "Browse…"
                            onClicked: root.browseCa()
                        }
                    }

                    FormRow {
                        label: "Domain"
                        visible: root.showEap

                        FormField {
                            id: domainField

                            placeholder: "optional"
                        }
                    }

                    FormRow {
                        label: "Anonymous id"
                        visible: root.showEap

                        FormField {
                            id: anonField

                            placeholder: "optional"
                        }
                    }

                    // A hint, a failure or what is wrong; then the buttons
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.leftMargin: root.formIndent
                        Layout.rightMargin: Theme.gapSmall
                        spacing: Theme.gap

                        Label {
                            Layout.fillWidth: true
                            text: root.form !== "" ? root.formHint.text : ""
                            color: root.formHint.bad ? Theme.bad : Theme.warn
                            font.pixelSize: Theme.smallFontSize
                            wrapMode: Text.Wrap
                            maximumLineCount: 3
                        }

                        Button {
                            visible: root.form === "" && root.openNetwork !== null && root.openNetwork.known
                            text: "Forget"
                            onClicked: Network.forget(root.openNetwork)
                        }

                        Button {
                            visible: root.form === ""
                            text: "Disconnect"
                            onClicked: Network.disconnect(root.openNetwork)
                        }

                        Button {
                            visible: root.form !== ""
                            text: "Cancel"
                            onClicked: root.closeRow()
                        }

                        // Dimmed until nothing is missing
                        Button {
                            visible: root.showFields && !root.formBusy
                            kind: "primary"
                            text: "Join"
                            enabled: root.formReady
                            onClicked: root.submitForm()
                        }
                    }
                }
            }

            Repeater {
                model: ScriptModel {
                    values: root.shownNetworks.slice(root.cut)
                }

                delegate: WifiRow {}
            }
        }
    }

    // A hidden network, or one not in the list (yet); a button, so it never
    // looks like a network. Without nmcli its form says so.
    Button {
        id: otherRow

        readonly property bool wanted: root.wifiListOpen && root.form !== "other"

        visible: wanted
        icon: Icons.plus
        text: "Other network"
        onClicked: root.openJoin("")
    }

    // Off, blocked, or no devices; as high as the list while fixed
    EmptyState {
        Layout.preferredHeight: root.emptyHeight(btTools, root.btListOpen)
        visible: root.tab === "bluetooth" && (!root.btListOpen || Bluez.devices.length === 0)
        text: Bluez.blocked ? "Bluetooth is blocked" : !Bluez.enabled ? "Bluetooth is off" : "No devices"
        reason: Bluez.blocked ? root.blockedReason : ""
    }

    // Paired, then Nearby; every row made (a short list)
    Flickable {
        id: btList

        Layout.fillWidth: true
        Layout.preferredHeight: root.listHeight(contentHeight, 0)
        visible: root.btListOpen && Bluez.devices.length > 0
        clip: true
        contentHeight: btRows.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height

        ScrollFade {
            flick: btList
            size: root.fadeSize
        }

        Column {
            id: btRows

            width: btList.width
            spacing: Theme.rowGap

            Section {
                width: parent.width
                visible: root.pairedDevices.length > 0 && root.nearbyDevices.length > 0
                first: true
                title: "Paired"
            }

            Repeater {
                model: ScriptModel {
                    values: root.pairedDevices
                }

                delegate: BtRow {}
            }

            Section {
                width: parent.width
                visible: root.nearbyDevices.length > 0
                first: root.pairedDevices.length === 0
                title: "Nearby"
            }

            Repeater {
                model: ScriptModel {
                    values: root.nearbyDevices
                }

                delegate: BtRow {}
            }
        }
    }

    // Pair new device (a search, "Searching…" while it runs), and Visible:
    // discoverable for a while, so a phone can find this machine and pair
    // from its side
    RowLayout {
        id: btTools

        Layout.fillWidth: true
        visible: root.btListOpen
        spacing: Theme.rowPadding

        Button {
            icon: Bluez.searching ? "" : Icons.plus
            text: "Pair new device"
            busy: Bluez.searching
            busyText: "Searching…"
            onClicked: Bluez.search()
        }

        Item {
            Layout.fillWidth: true
        }

        Label {
            text: "Visible"
            color: Theme.inkDim
            font.pixelSize: Theme.smallFontSize
        }

        Switch {
            Layout.rightMargin: Theme.rowPadding
            name: "Visible"
            checked: Bluez.visible
            onToggled: Bluez.setVisible(!Bluez.visible)
        }
    }
}
