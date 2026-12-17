import QtQuick

import qs.services
import qs.theme

// A lock surface's background (lock.background): the theme's ground, or with
// "wallpaper" (and something giving one, Bus.wallpaper) the monitor's
// wallpaper under lockDim. The wallpaper loads asynchronously over the
// colour, so the first frame doesn't wait for it.
Item {
    id: root

    // The monitor's output name, for its wallpaper
    property string output: ""

    readonly property bool wallpaper: Settings.lock.background === "wallpaper" && Bus.wallpaper !== null

    Rectangle {
        anchors.fill: parent
        color: Theme.ground
    }

    Image {
        anchors.fill: parent
        visible: root.wallpaper
        source: root.wallpaper ? Bus.wallpaperFor(root.output) : ""
        asynchronous: true
        fillMode: Image.PreserveAspectCrop
        sourceSize.width: width
        sourceSize.height: height
    }

    Rectangle {
        anchors.fill: parent
        visible: root.wallpaper
        color: Theme.lockDim
    }
}
