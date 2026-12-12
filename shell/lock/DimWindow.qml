import QtQuick
import Quickshell
import Quickshell.Wayland

import qs.services
import qs.theme

// The idle dim of one monitor (idle.dim): an overlay layer surface (namespace
// "myelin-dim") that fades to idle.dimOpacity black. It takes no
// input and no keyboard; shell.qml creates one per monitor while Idle.dimmed
// and removes it on the first input.
// qmllint disable uncreatable-type
PanelWindow {
    // qmllint enable uncreatable-type
    id: root

    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "myelin-dim"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    // Clicks and the pointer reach the windows below (and count as activity)
    mask: Region {}

    Rectangle {
        id: shade

        anchors.fill: parent
        // An overlay that darkens the screen, not a theme colour: black in
        // every palette
        color: "black"
        opacity: 0
    }

    // Started with the window, which exists only while dimmed
    NumberAnimation {
        target: shade
        property: "opacity"
        to: Settings.idle.dimOpacity
        duration: Theme.idleDimDuration
        running: true
    }
}
