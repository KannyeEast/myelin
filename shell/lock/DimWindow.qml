import QtQuick
import Quickshell
import Quickshell.Wayland

import qs.services
import qs.theme

// The idle dim of one monitor (idle.dim): an overlay layer surface (namespace
// "myelin-dim") that fades to idle.dimOpacity black while `dimmed` and back
// out when it drops (the first input), each from where the shade is. It takes
// no input and no keyboard; IdleDim creates one per monitor and removes it
// once the lift has run.
// qmllint disable uncreatable-type
PanelWindow {
    // qmllint enable uncreatable-type
    id: root

    property bool dimmed: false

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

    // Explicit animations, started on each change: a Behavior would read
    // the duration of the state it leaves
    NumberAnimation {
        id: darken

        target: shade
        property: "opacity"
        to: Settings.idle.dimOpacity
        duration: Theme.idleDimDuration
    }

    NumberAnimation {
        id: lift

        target: shade
        property: "opacity"
        to: 0
        duration: Theme.idleLiftDuration
        easing.type: Easing.OutCubic
    }

    function follow(): void {
        if (dimmed) {
            lift.stop();
            darken.restart();
        } else {
            darken.stop();
            lift.restart();
        }
    }

    onDimmedChanged: follow()
    Component.onCompleted: follow()
}
