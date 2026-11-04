import QtQuick

import qs.theme

Rectangle {
    id: root

    property bool checked: false

    signal toggled

    implicitWidth: 34
    implicitHeight: 19
    radius: height / 2
    color: checked ? Theme.accent : Theme.divider

    Behavior on color {
        ColorAnimation {
            duration: Theme.quickDuration
        }
    }

    Rectangle {
        width: 15
        height: 15
        radius: width / 2
        anchors.verticalCenter: parent.verticalCenter
        x: root.checked ? root.width - width - 2 : 2
        color: Theme.text

        Behavior on x {
            NumberAnimation {
                duration: Theme.quickDuration
                easing.type: Easing.OutCubic
            }
        }
    }

    TapHandler {
        onTapped: root.toggled()
    }
}
