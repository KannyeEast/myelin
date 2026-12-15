import QtQuick

import qs.theme

// One line of the island's text (a Label) that scrolls while it doesn't fit:
// it waits Theme.scrollPause at the start, moves left at Theme.scrollSpeed
// until its end shows, waits again, moves back, and starts over. Text, font
// or width changing take it back to the start, waiting first. Only with full
// motion (Theme.textScroll) and while it is visible; else it stands still and
// is cut short at the right like a Label. `text`, `color`, `font`: the
// Label's. `truncated`: the text is wider than the item. `scrolling`: it
// scrolls now. `offset`: how far it has moved left (0, or less).
Item {
    id: root

    property alias text: label.text
    property alias color: label.color
    property alias font: label.font
    // The text's own width against the item's (never Text.truncated: the
    // elide that follows `scrolling` would flip it)
    readonly property bool truncated: label.implicitWidth > width
    readonly property bool scrolling: truncated && visible && Theme.textScroll
    readonly property real offset: label.x
    // How far the end lies past the right edge
    readonly property real overflow: Math.max(0, label.implicitWidth - width)

    implicitWidth: label.implicitWidth
    implicitHeight: label.implicitHeight
    clip: true

    // Back to the start, then on again if it should scroll; the animation
    // reads its distance and durations when it starts
    function restart(): void {
        scroll.stop();
        label.x = 0;
        if (scrolling)
            scroll.start();
    }

    onScrollingChanged: Qt.callLater(restart)
    onTextChanged: Qt.callLater(restart)
    onOverflowChanged: Qt.callLater(restart)
    Component.onCompleted: Qt.callLater(restart)

    Label {
        id: label

        width: root.scrolling ? implicitWidth : root.width
        elide: root.scrolling ? Text.ElideNone : Text.ElideRight
    }

    SequentialAnimation {
        id: scroll

        loops: Animation.Infinite

        PauseAnimation {
            duration: Theme.scrollPause
        }

        NumberAnimation {
            target: label
            property: "x"
            to: -root.overflow
            duration: Math.round(1000 * root.overflow / Theme.scrollSpeed)
        }

        PauseAnimation {
            duration: Theme.scrollPause
        }

        NumberAnimation {
            target: label
            property: "x"
            to: 0
            duration: Math.round(1000 * root.overflow / Theme.scrollSpeed)
        }
    }
}
