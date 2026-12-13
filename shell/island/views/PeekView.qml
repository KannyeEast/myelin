pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.controls
import qs.island
import qs.patterns
import qs.services
import qs.theme
import qs.widgets

// Peek: one row with only what changed, shown for a moment instead of the
// bar. It hangs from the top edge like the rest notch.
//
// A level peek (volume, brightness, the keyboard light): an icon, the level
// as a slider and its value; a repeat key moves the fill in place. Muted: a
// grey fill, the struck speaker and "Muted". A status peek has the same
// shape with text in place of the slider: "WH-1000XM4 · now playing here"
// (the default output switched; headphones or a speaker), "Keyboard layout
// · English (US)".
//
// A wide peek, one shape, one slot: a lead (the notification's picture, else
// its app's icon, else a glyph for its kind), two lines ("App · Summary", one
// line of the body) and a right slot, the only part that changes: progress,
// `+n` for the peeks waiting, or under the pointer the first two actions as
// buttons (the default one primary). The summary peek (more notifications
// waiting than peek.collapse) is the same shape: "4 new · App, App" and the
// newest one's line. The pairing peek too: the Bluetooth glyph, "Bluetooth
// · Pixel 8 wants to pair", the code (digits typed on the device so far
// lit) and its answers (PairAnswers) in the right slot.
//
// The pointer: on it the peek waits (Island holds it) and never grows or
// takes the focus. A click opens the full state behind it; on a
// notification with actions it runs the default (else the first) action
// instead (peek.click "action"), one without actions (or with peek.click
// "panel") opens the state its notifications.clickOpens rule names (else
// the history); the summary opens the history, the pairing peek the
// network view, the layout peek nothing (it ends). Scrolling up or a middle
// click dismisses it to the history; scrolling down does nothing. A
// right-click dismisses a notification (out of the history too).
//
// IslandBody has two of these (IslandState.peekSlot): this one follows
// IslandState's peek while its slot is the one in use, and keeps what it
// showed while it fades out.
IslandView {
    id: root

    // 0 or 1: which of IslandBody's peek views this is
    required property int slot

    attached: true

    // What it shows (IslandState.peekKind, peekData)
    property string kind: ""
    property var info: ({})

    Binding {
        target: root
        property: "kind"
        value: IslandState.peekKind
        when: IslandState.peekSlot === root.slot
        restoreMode: Binding.RestoreNone
    }
    Binding {
        target: root
        property: "info"
        value: IslandState.peekData
        when: IslandState.peekSlot === root.slot
        restoreMode: Binding.RestoreNone
    }

    readonly property bool isLevel: IslandState.levelPeeks.includes(kind)
    readonly property bool isStatus: Peeks.statusPeeks.includes(kind)
    readonly property bool wide: IslandState.widePeeks.includes(kind)
    readonly property bool muted: kind === "volume" && info.muted === true
    // The notification on the peek; follows the app's updates while it shows,
    // null once it is gone
    readonly property NotificationEntry entry: kind === "notification" ? info.entry ?? null : null
    // The summary's notifications, and the newest of them
    readonly property var collapsed: kind === "summary" ? Peeks.collapsible : []
    readonly property NotificationEntry newest: kind === "summary" ? Peeks.newest : null
    // The actions under the pointer: the first two
    readonly property var actions: hover.hovered && entry ? Array.from(entry.actions).slice(0, 2) : []
    // Left and right of the row
    readonly property int padding: wide ? Theme.notificationPeekPadding : Theme.peekPadding

    // The dock's speaker, with an x when muted; a sun for brightness, a
    // keyboard for its light; headphones or the speaker for an output, the
    // languages glyph for the layout
    readonly property var icons: ({
            volume: Icons.volume2,
            muted: Icons.volumeX,
            brightness: Icons.sun,
            keyboard: Icons.keyboard,
            output: info.headphones ? Icons.headphones : Icons.volume2,
            layout: Icons.languages
        })

    // The pairing request on the peek (empty once it ended, while the peek
    // fades out)
    readonly property string request: kind === "pairing" ? Bluez.requestKind : ""
    // Its answers take clicks: the peek has been fully in for
    // Theme.pairingArmDelay with this request (a new request or kind starts
    // the wait again); until then they show disabled
    property bool armed: false
    readonly property string armedFor: kind === "pairing" && active && opacity === 1 && request !== "" ? request + "\n" + Bluez.requestName : ""

    onArmedForChanged: {
        armed = false;
        if (armedFor !== "")
            armTimer.restart();
        else
            armTimer.stop();
    }

    Timer {
        id: armTimer

        interval: Theme.pairingArmDelay
        onTriggered: root.armed = true
    }

    // A status peek's text and the value with it
    function statusText(): string {
        return kind === "output" ? info.name ?? "" : "Keyboard layout";
    }
    function statusValue(): string {
        return kind === "output" ? "now playing here" : info.name ?? "";
    }

    // A pairing code as styled text, a passkey (6 digits) spaced in threes
    // ("482 913"); the first `lit` digits (typed on the device) in the
    // accent
    function code(text: string, lit: int): string {
        const chars = Array.from(text).map(c => c === "<" ? "&lt;" : c === "&" ? "&amp;" : c);
        const spaced = part => part.map((c, i) => (i > 0 && i % 3 === 0 && chars.length === 6 ? " " : "") + c).join("");
        const all = spaced(chars);
        if (lit <= 0)
            return all;
        const cut = spaced(chars.slice(0, lit)).length;
        return `<font color="${Theme.accentInk}">${all.slice(0, cut)}</font>${all.slice(cut)}`;
    }

    // The first line: "App · Summary", or the summary's "4 new · App, App",
    // or "Bluetooth · Pixel 8 wants to pair" for a code to confirm, else
    // "Bluetooth · Pixel 8" (empty for a notification or request gone while
    // its peek fades out)
    function title(): string {
        if (kind === "pairing")
            return request === "" ? "" : "Bluetooth · " + Bluez.requestName + (request === "confirm" ? " wants to pair" : "");
        if (kind !== "summary")
            return entry ? [entry.appName, entry.summary].filter(t => t !== "").join(" · ") : "";
        const apps = collapsed.map(e => e.appName).filter((a, i, all) => a !== "" && all.indexOf(a) === i);
        return [collapsed.length + " new"].concat(apps.length > 0 ? [apps.join(", ")] : []).join(" · ");
    }

    // The second line: the body as one line; the summary's newest
    // "Summary: body"; the pairing request: its code to confirm, the code to
    // type on the device, or what it wants
    function line(): string {
        if (kind === "pairing") {
            if (answers.display)
                return "Type " + code(Bluez.requestCode, request === "displayPasskey" ? Bluez.requestEntered : 0) + " on it";
            return request === "confirm" ? "Code " + code(Bluez.requestCode, 0) : request === "service" ? "Wants to use a service" : request === "authorize" ? "Wants to pair" : "";
        }
        if (kind !== "summary")
            return entry ? Notifications.plainText(entry.body) : "";
        return newest ? [newest.summary, Notifications.plainText(newest.body)].filter(t => t !== "").join(": ") : "";
    }

    // A click before the pairing answers are armed was meant for what was
    // there before: it does nothing
    function clicked(): void {
        if (kind === "pairing" && !armed)
            return;
        if (kind === "notification" && Settings.peek.click === "action" && Notifications.invoke(entry, ""))
            IslandState.closeWith("clicked");
        else
            IslandState.openPeekTarget(kind === "notification" ? Notifications.clickTarget(entry) : "");
    }

    // One of its actions (a button under the pointer)
    function act(id: string): void {
        if (Notifications.invoke(entry, id))
            IslandState.closeWith("clicked");
    }

    function rightClicked(): void {
        if (kind === "notification")
            Notifications.dismiss(entry);
        IslandState.closeWith("dismissed");
    }

    // Ends the peek; a notification stays in the history (the summary's
    // stay there too: Peeks.summaryDone)
    function dismissToHistory(): void {
        IslandState.closeWith("dismissed");
    }

    // Wheel angle up not yet turned into a dismiss (touchpads send small
    // steps): one notch (120) up dismisses; down takes back what came up
    property real wheelRest: 0

    onInfoChanged: wheelRest = 0

    function wheel(event: var): void {
        // The direction the wheel or the fingers moved: with natural
        // scrolling the deltas come inverted
        const up = event.inverted ? -event.angleDelta.y : event.angleDelta.y;
        wheelRest = Math.max(0, wheelRest + up);
        if (wheelRest >= 120) {
            wheelRest = 0;
            dismissToHistory();
        }
    }

    implicitWidth: wide ? Theme.notificationPeekWidth : Theme.peekWidth
    implicitHeight: wide ? Theme.notificationPeekHeight : Theme.peekHeight
    radius: wide ? Theme.notificationPeekRadius : Theme.peekRadius

    HoverHandler {
        id: hover
    }

    TapHandler {
        onTapped: root.clicked()
    }

    TapHandler {
        acceptedButtons: Qt.RightButton
        onTapped: root.rightClicked()
    }

    TapHandler {
        acceptedButtons: Qt.MiddleButton
        onTapped: root.dismissToHistory()
    }

    WheelHandler {
        target: null
        onWheel: event => root.wheel(event)
    }

    // Volume, brightness, keyboard light: shown, not moved here (a click
    // goes to the peek: it opens the sound view). Status: text in place of
    // the slider.
    LevelRow {
        id: levelRow

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: root.padding
        anchors.rightMargin: root.padding
        anchors.verticalCenter: parent.verticalCenter
        visible: root.isLevel || root.isStatus
        enabled: false
        icon: root.icons[root.muted ? "muted" : root.kind] ?? ""
        value: root.info.level ?? 0
        muted: root.muted
        text: root.isStatus ? root.statusText() : ""
        // Only once it shows: a new peek's level is there at once
        animated: root.active && root.opacity === 1
    }

    Binding {
        target: levelRow
        property: "valueText"
        value: root.statusValue()
        when: root.isStatus
    }

    // Notification, summary, pairing: lead, two lines, right slot
    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: root.padding
        anchors.rightMargin: root.padding
        visible: root.wide
        spacing: Theme.rowPadding

        NotificationIcon {
            // Not the bell for a notification or request gone while its peek
            // fades out
            opacity: root.entry !== null || root.kind === "summary" || root.request !== "" ? 1 : 0
            size: Theme.peekIconSize
            radius: Theme.peekPictureRadius
            image: root.entry?.image ?? ""
            icon: root.entry?.appIcon ?? ""
            app: root.kind === "pairing" ? "Bluetooth" : root.entry?.appName ?? ""
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 1

            Label {
                Layout.fillWidth: true
                text: root.title()
                color: root.entry?.critical ? Theme.bad : Theme.ink
                tabular: root.kind === "summary"
                font.pixelSize: Theme.smallFontSize
                font.weight: Font.DemiBold
                textFormat: Text.PlainText
            }

            Label {
                Layout.fillWidth: true
                visible: text !== ""
                text: root.line()
                color: Theme.inkDim
                tabular: root.kind === "pairing"
                font.pixelSize: Theme.tinyFontSize
                textFormat: root.kind === "pairing" ? Text.StyledText : Text.PlainText
            }
        }

        // The right slot: progress and the count waiting; the actions while
        // the pointer is on it; a pairing request's answers (PairAnswers,
        // armed: see above)
        Track {
            visible: root.actions.length === 0 && (root.entry?.progress ?? -1) >= 0
            implicitWidth: Theme.peekProgressWidth
            color: Theme.hover
            value: (root.entry?.progress ?? 0) / 100
        }

        Chip {
            visible: root.actions.length === 0 && root.kind === "notification" && Notifications.queue.length > 0
            text: "+" + Notifications.queue.length
        }

        PairAnswers {
            id: answers

            visible: root.request !== ""
            enabled: root.armed
        }

        Repeater {
            model: root.actions

            Button {
                required property var modelData

                readonly property bool isDefault: modelData.identifier === "default"

                kind: isDefault ? "primary" : "secondary"
                text: isDefault && modelData.text === "" ? "Open" : modelData.text
                onClicked: root.act(modelData.identifier)
            }
        }
    }
}
