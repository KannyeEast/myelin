import QtQuick
import Quickshell
import Quickshell.Widgets

import qs.theme

// A notification's picture: its image, else its app's themed icon, else a
// glyph for its kind: a battery for power notifications (UPower, a power
// daemon), Bluetooth's for Bluetooth ones, else a bell. Square, `size` px;
// the picture's corners rounded by `radius`.
Item {
    id: root

    // An image URL (file:// or Quickshell's image-data URL), "" if none
    property string image: ""
    // A themed icon name, "" if none
    property string icon: ""
    // The app's name: picks the glyph
    property string app: ""
    property int size: Theme.notificationIconSize
    property int radius: 0

    readonly property string iconSource: icon !== "" ? Quickshell.iconPath(icon, true) : ""
    readonly property bool pictureShown: image !== "" && picture.status === Image.Ready
    readonly property string glyph: /power|battery/i.test(app) ? Icons.battery : /bluetooth|blueman|bluez/i.test(app) ? Icons.bluetooth : Icons.bell

    implicitWidth: size
    implicitHeight: size

    // Rounded corners need the clipping shader (ClippingRectangle); a square
    // picture is drawn without it
    ClippingRectangle {
        id: rounded

        anchors.fill: parent
        visible: root.radius > 0 && root.pictureShown
        radius: root.radius
        color: "transparent"
    }

    Image {
        id: picture

        parent: root.radius > 0 ? rounded.contentItem : root
        anchors.fill: parent
        visible: root.pictureShown
        source: root.image
        sourceSize: Qt.size(root.size * 2, root.size * 2)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }

    IconImage {
        anchors.fill: parent
        visible: !root.pictureShown && root.iconSource !== ""
        source: root.iconSource
        asynchronous: true
    }

    Icon {
        anchors.centerIn: parent
        visible: !root.pictureShown && root.iconSource === ""
        path: root.glyph
    }
}
