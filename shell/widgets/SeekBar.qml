import QtQuick

import qs.theme

// Where playback is in a track, 0..1. Seekable: a click jumps there; a drag
// shows where it will land and jumps once on release, so the player gets one
// request, not one per pixel moved. While the pointer is on it (or drags),
// `pointerValue` is the value under it, and a line across the track there
// carries `bubbleText` (the view's: the time under the pointer) above it.
Item {
    id: root

    required property real value
    property bool seekable: false
    property string bubbleText: ""
    // 0..1 under the pointer while it holds the bar
    property real dragValue: 0
    readonly property bool dragging: area.pressed
    // What the bar shows: the drag target while dragging, else the position
    readonly property real shown: dragging ? dragValue : value
    // 0..1 under the pointer while it is on the bar or drags; -1 else
    readonly property real pointerValue: dragging ? dragValue : hover.hovered ? at(hover.point.position.x) : -1

    signal seeked(value: real)

    implicitHeight: Theme.seekHeight

    function at(x: real): real {
        return Math.max(0, Math.min(1, x / width));
    }

    Track {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: root.seekable ? Theme.trackHeight : Theme.trackHeightThin
        value: root.shown
    }

    HoverHandler {
        id: hover

        enabled: root.seekable
    }

    MouseArea {
        id: area

        anchors.fill: parent
        enabled: root.seekable
        onPressed: mouse => root.dragValue = root.at(mouse.x)
        onPositionChanged: mouse => root.dragValue = root.at(mouse.x)
        onReleased: root.seeked(root.dragValue)
    }

    // The pointer's place: a line across the track, the bubble over it
    // (kept inside the bar's width)
    Item {
        visible: root.pointerValue >= 0
        x: Math.round(root.pointerValue * root.width)
        height: parent.height

        Rectangle {
            anchors.horizontalCenter: parent.left
            anchors.verticalCenter: parent.verticalCenter
            width: Theme.seekCursorWidth
            height: parent.height
            radius: width / 2
            color: Theme.ink
        }

        Rectangle {
            x: Math.max(-parent.x, Math.min(root.width - parent.x - width, -width / 2))
            y: -height - Theme.gapTight
            visible: root.bubbleText !== ""
            implicitWidth: bubble.implicitWidth + 2 * Theme.gapSmall
            implicitHeight: bubble.implicitHeight + 2 * Theme.gapTight
            radius: Theme.trackRadius
            color: Theme.surfaceSolid
            border.width: 1
            border.color: Theme.border

            Label {
                id: bubble

                anchors.centerIn: parent
                text: root.bubbleText
                tabular: true
                font.pixelSize: Theme.tinyFontSize
            }
        }
    }
}
