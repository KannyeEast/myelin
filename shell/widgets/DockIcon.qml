import QtQuick

import qs.island
import qs.theme

// A status icon in the dock; clicking it opens or closes its state.
Item {
    id: root

    // An Icons property
    required property string path
    required property string mode
    property color color: Theme.inkDim
    // Small count on the icon, hidden at 0
    property int count: 0

    readonly property bool open: IslandState.mode === mode

    implicitWidth: Theme.dockIconSize
    implicitHeight: Theme.dockIconSize

    Rectangle {
        anchors.centerIn: parent
        width: 22
        height: 22
        radius: width / 2
        color: root.open ? Theme.accentSoft : hover.hovered ? Theme.hover : "transparent"

        Behavior on color {
            ColorAnimation {
                duration: Theme.quickDuration
            }
        }
    }

    Icon {
        anchors.centerIn: parent
        width: Theme.dockIconSize
        height: Theme.dockIconSize
        path: root.path
        color: root.open ? Theme.accent : root.color
    }

    Rectangle {
        visible: root.count > 0
        x: parent.width - 4
        y: -4
        width: Math.max(10, badge.implicitWidth + 4)
        height: 10
        radius: height / 2
        color: Theme.accent

        Label {
            id: badge

            anchors.centerIn: parent
            text: root.count
            color: Theme.inkOnAccent
            font.pixelSize: 7
            font.weight: Font.Bold
        }
    }

    HoverHandler {
        id: hover
        margin: 5
    }

    TapHandler {
        margin: 5
        onTapped: IslandState.togglePanel(root.mode)
    }
}
