import QtQuick

// The idle dim's shade: black over the whole item but `hole` (the island's
// hit area while the countdown peeks, so the peek stays readable; empty:
// none). Four rectangles around the hole, which never overlap, so the
// item's opacity is the shade's. A surface mask only stops input; the hole
// has to be painted. The hole is a rectangle: the island's transparent
// corners in it stay undimmed.
Item {
    id: root

    property rect hole: Qt.rect(0, 0, 0, 0)

    readonly property bool cut: hole.width > 0 && hole.height > 0
    readonly property real holeTop: cut ? Math.max(0, hole.y) : height
    readonly property real holeBottom: cut ? Math.min(height, hole.y + hole.height) : height

    // An overlay that darkens the screen, not a theme colour: black in
    // every palette
    Rectangle {
        width: parent.width
        height: root.holeTop
        color: "black"
    }
    Rectangle {
        y: root.holeBottom
        width: parent.width
        height: parent.height - root.holeBottom
        color: "black"
    }
    Rectangle {
        y: root.holeTop
        width: root.cut ? Math.max(0, root.hole.x) : 0
        height: root.holeBottom - root.holeTop
        color: "black"
    }
    Rectangle {
        x: root.cut ? Math.min(parent.width, root.hole.x + root.hole.width) : parent.width
        y: root.holeTop
        width: parent.width - x
        height: root.holeBottom - root.holeTop
        color: "black"
    }
}
