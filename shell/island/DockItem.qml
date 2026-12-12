import QtQuick

import qs.theme
import qs.widgets

// One icon in the dock: a dockItemSize square that is its hit target and
// hover disc, the glyph in the middle; clicking it opens or closes its state.
// The open one has no disc (the frame's tab around it is the highlight) and
// an accent glyph. Hovered, it names its state in the caption slot.
Item {
    id: root

    // An Icons property
    required property string path
    required property string mode
    // Its view's registry title, for the caption
    property string title: ""
    property color color: Theme.inkDim
    // Small count on the glyph, hidden at 0
    property int count: 0

    readonly property bool open: IslandState.mode === mode
    // Its glyph's centre in the dock, for the tab (set by Dock)
    property real centreInDock: 0
    // The glyph's centre in this item: centring rounds the glyph to whole
    // px (anchors.alignWhenCentered), so it can sit half a px off the
    // item's centre
    readonly property real glyphCentre: glyph.x + glyph.width / 2

    implicitWidth: Theme.dockItemSize
    implicitHeight: Theme.dockItemSize

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: !root.open && hover.hovered ? Theme.hover : "transparent"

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

    CaptionSource {
        hovered: hover.hovered
        icon: root.path
        name: root.title
    }

    TapHandler {
        property int pressSerial: -1

        // Released after a close (Escape) that came while it was held: nothing
        onPressedChanged: if (pressed)
            pressSerial = IslandState.closeSerial
        onTapped: if (pressSerial === IslandState.closeSerial)
            IslandState.togglePanel(root.mode)
    }
}
