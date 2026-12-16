import QtQuick

import qs.theme

// A line icon: one of the Icons paths (Lucide, on a 24x24 grid), scaled to
// the item's size (Theme.iconSize unless set) and stroked in color. The stroke scales
// with it: 2 on the grid is 1.33 px at 16. The box stays the same whatever
// the path, so swapping paths (play/pause) never moves a layout.
//
// Drawn by Qt's SVG renderer at the item's pixel size, as one stroked path:
// a translucent colour blends once (a stroke drawn in pieces blends twice
// where they overlap, and every corner shows as a brighter dot), and the
// software renderer (the gallery) draws it the same way.
Item {
    id: root

    // An Icons property, e.g. Icons.wifiOff
    required property string path
    property color color: Theme.inkDim
    // On the 24 grid
    property real strokeWidth: 2

    implicitWidth: Theme.iconSize
    implicitHeight: Theme.iconSize

    Image {
        anchors.fill: parent
        visible: root.path !== ""
        // In device pixels: drawn for the screen, never stretched
        sourceSize.width: Math.ceil(root.width * Screen.devicePixelRatio)
        sourceSize.height: Math.ceil(root.height * Screen.devicePixelRatio)
        smooth: true
        // Percent-encoded: Qt.btoa(string) is deprecated and warns on every call
        source: root.path === "" ? "" : "data:image/svg+xml;charset=utf-8," + encodeURIComponent(`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="${Qt.rgba(root.color.r, root.color.g, root.color.b, 1)}" stroke-opacity="${root.color.a}" stroke-width="${root.strokeWidth}" stroke-linecap="round" stroke-linejoin="round"><path d="${root.path}"/></svg>`)
    }
}
