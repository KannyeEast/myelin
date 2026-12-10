import QtQuick
import Quickshell
import Quickshell.Widgets

// A notification's picture: its image, else its app's themed icon, else a
// bell. Square, `size` px.
Item {
    id: root

    // An image URL (file:// or Quickshell's image-data URL), "" if none
    property string image: ""
    // A themed icon name, "" if none
    property string icon: ""
    property int size: 20

    readonly property string iconSource: icon !== "" ? Quickshell.iconPath(icon, true) : ""

    implicitWidth: size
    implicitHeight: size

    Image {
        id: picture

        anchors.fill: parent
        visible: root.image !== "" && status === Image.Ready
        source: root.image
        sourceSize: Qt.size(root.size * 2, root.size * 2)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }

    IconImage {
        anchors.fill: parent
        visible: !picture.visible && root.iconSource !== ""
        source: root.iconSource
        asynchronous: true
    }

    Icon {
        anchors.centerIn: parent
        visible: !picture.visible && root.iconSource === ""
        path: "M4 11V7a4 4 0 0 1 8 0v4l1.4 1.4H2.6z M6.6 14a1.5 1.5 0 0 0 2.8 0"
    }
}
