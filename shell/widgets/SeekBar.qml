import QtQuick

import qs.theme

// Where playback is in a track, 0..1. Seekable: a click jumps there; a drag
// shows where it will land and jumps once on release, so the player gets one
// request, not one per pixel moved.
Item {
    id: root

    required property real value
    property bool seekable: false
    // 0..1 under the pointer while it holds the bar
    property real dragValue: 0
    readonly property bool dragging: area.pressed
    // What the bar shows: the drag target while dragging, else the position
    readonly property real shown: dragging ? dragValue : value

    signal seeked(value: real)

    implicitHeight: Theme.seekHeight

    function at(x: real): real {
        return Math.max(0, Math.min(1, x / width));
    }

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: root.seekable ? Theme.trackHeight : Theme.trackHeightThin
        radius: Theme.trackRadius
        color: Theme.hairline

        Rectangle {
            width: parent.width * root.shown
            height: parent.height
            radius: Theme.trackRadius
            color: Theme.accent
        }
    }

    MouseArea {
        id: area

        anchors.fill: parent
        enabled: root.seekable
        onPressed: mouse => root.dragValue = root.at(mouse.x)
        onPositionChanged: mouse => root.dragValue = root.at(mouse.x)
        onReleased: root.seeked(root.dragValue)
    }
}
