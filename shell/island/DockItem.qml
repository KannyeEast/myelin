import QtQuick

import qs.theme
import qs.widgets

// One icon in the dock: a dockItemSize square that is its hit target and
// hover disc, the glyph in the middle; clicking it opens or closes its state.
Item {
    id: root

    // An Icons property
    required property string path
    required property string mode
    property color color: Theme.inkDim
    // Small count on the glyph, hidden at 0
    property int count: 0

    readonly property bool open: IslandState.mode === mode

    implicitWidth: Theme.dockItemSize
    implicitHeight: Theme.dockItemSize

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: root.open ? Theme.accentSoft : hover.hovered ? Theme.hover : "transparent"

        Behavior on color {
            ColorAnimation {
                duration: Theme.quickDuration
            }
        }
    }

    Icon {
        id: glyph

        anchors.centerIn: parent
        width: Theme.dockIconSize
        height: Theme.dockIconSize
        path: root.path
        color: root.open ? Theme.accent : root.color
    }

    // At the glyph's top right corner
    Rectangle {
        visible: root.count > 0
        x: glyph.x + glyph.width - 4
        y: glyph.y - 4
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
    }

    TapHandler {
        onTapped: IslandState.togglePanel(root.mode)
    }
}
