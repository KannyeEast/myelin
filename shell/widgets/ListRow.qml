import QtQuick
import QtQuick.Layouts

import qs.theme

// A row in a panel list: highlights on hover or when selected, clickable.
Rectangle {
    id: root

    default property alias content: row.data
    property bool selected: false
    property int sidePadding: 10

    signal clicked

    Layout.fillWidth: true
    implicitWidth: row.implicitWidth + 2 * sidePadding
    implicitHeight: row.implicitHeight + 16
    radius: Theme.rowRadius
    color: selected ? Theme.accentSoft : hover.hovered ? Theme.rowHover : "transparent"

    Behavior on color {
        ColorAnimation {
            duration: Theme.quickDuration
        }
    }

    HoverHandler {
        id: hover
    }

    TapHandler {
        onTapped: root.clicked()
    }

    RowLayout {
        id: row

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: root.sidePadding
        anchors.rightMargin: root.sidePadding
        spacing: 12
    }
}
