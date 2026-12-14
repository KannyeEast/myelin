import QtQuick
import QtQuick.Layouts

import qs.controls
import qs.services
import qs.theme

import "PairKinds.js" as PairKinds

// The answers to the open Bluetooth pairing request (Bluez), as the network
// view's prompt and the pairing peek show them: Reject / Pair for a code to
// confirm, Reject / Allow for a device pairing from its side or asking for a
// service, Cancel / Pair for a code typed here (`typed`, submitted), Cancel
// alone for a code shown to type on the device (it stops the pairing).
RowLayout {
    id: root

    // The code typed for a passkey or PIN request
    property string typed: ""

    readonly property string request: Bluez.requestKind
    readonly property bool entry: PairKinds.entry.includes(request)
    readonly property bool display: PairKinds.display.includes(request)

    // Only as wide as its buttons (a nested layout would fill the row)
    Layout.fillWidth: false
    spacing: Theme.rowPadding

    Button {
        text: root.entry || root.display ? "Cancel" : "Reject"
        onClicked: Bluez.reject()
    }

    Button {
        visible: !root.display
        kind: "primary"
        text: root.entry || root.request === "confirm" ? "Pair" : "Allow"
        onClicked: root.entry ? Bluez.submit(root.typed) : Bluez.accept()
    }
}
