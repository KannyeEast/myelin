import QtQuick
import Quickshell.Widgets

import qs.theme

// A picture in a frame with rounded corners and a 1 px hairline border, the
// border inside the frame's size: `source` cropped to fill it, decoded
// asynchronously at twice the frame's size (not the file's full size). The
// frame's fill shows while there is no picture or it is still loading. The
// size and `radius` are the user's (Theme.thumb*, Theme.preview*).
ClippingRectangle {
    id: root

    property alias source: image.source

    color: Theme.hover
    border.width: 1
    border.color: Theme.hairline

    Image {
        id: image

        anchors.fill: parent
        visible: status === Image.Ready
        sourceSize: Qt.size(2 * root.width, 2 * root.height)
        asynchronous: true
        fillMode: Image.PreserveAspectCrop
    }
}
