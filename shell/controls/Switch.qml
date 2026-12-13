import QtQuick

import qs.theme

// Turns a real thing on or off (a radio, the kill switch, visibility); never
// for navigation. A click emits `toggled`; the view sets `checked` from the
// thing itself. Dimmed while disabled (the hardware decides: rfkill). The
// tap grabs the press (WithinBounds), so a row under it doesn't see the
// click as its own.
Rectangle {
    id: root

    property bool checked: false
    property string name: ""

    signal toggled

    implicitWidth: Theme.switchWidth
    implicitHeight: Theme.switchHeight
    radius: height / 2
    color: checked ? Theme.accent : Theme.divider
    opacity: enabled ? 1 : Theme.disabledOpacity

    Accessible.role: Accessible.CheckBox
    Accessible.name: name
    Accessible.checkable: true
    Accessible.checked: checked

    Behavior on color {
        ColorAnimation {
            duration: Theme.quickDuration
        }
    }

    TapHandler {
        gesturePolicy: TapHandler.WithinBounds
        onTapped: root.toggled()
    }

    Rectangle {
        // As far from the ends as from the top and bottom
        readonly property int inset: Math.floor((root.height - height) / 2)

        width: Theme.switchKnob
        height: Theme.switchKnob
        radius: width / 2
        anchors.verticalCenter: parent.verticalCenter
        x: root.checked ? root.width - width - inset : inset
        color: Theme.knob

        Behavior on x {
            NumberAnimation {
                duration: Theme.quickDuration
                easing.type: Easing.OutCubic
            }
        }
    }
}
