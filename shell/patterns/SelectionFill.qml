import QtQuick

import qs.controls
import qs.theme

// A row's ground in a list: the selection fill while `selected` (fading
// over Theme.quickDuration), else the hover fill while `hovered`. Covers
// its parent; give it the row's radius and declare it before the row's
// content. ItemRow and the notifications view's entries use it.
Item {
    id: root

    property bool selected: false
    property bool hovered: false
    property real radius: 0

    anchors.fill: parent

    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: root.selected ? Theme.selection : "transparent"

        Behavior on color {
            ColorAnimation {
                duration: Theme.quickDuration
            }
        }
    }

    HoverFill {
        radius: root.radius
        color: Theme.hover
        shown: root.hovered && !root.selected
    }
}
