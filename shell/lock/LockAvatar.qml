import QtQuick
import Quickshell.Widgets

import qs.services
import qs.theme

// The user's picture on the lock screen: a circle in the accent with the
// initial of Account.name (its first character, a whole code point, upper
// case), and over it Account.picture when there is one (decoded
// asynchronously, cropped to the circle; one that isn't an image leaves the
// initial).
ClippingRectangle {
    id: root

    implicitWidth: Theme.lockAvatarSize
    implicitHeight: Theme.lockAvatarSize
    radius: width / 2
    color: Theme.accent

    Text {
        anchors.centerIn: parent
        text: (Array.from(Account.name)[0] ?? "").toUpperCase()
        color: Theme.inkOnAccent
        font.family: Theme.font
        font.pixelSize: Theme.lockInitialSize
        font.weight: Font.Bold
    }

    Image {
        anchors.fill: parent
        visible: status === Image.Ready
        source: Account.picture !== "" ? "file://" + Account.picture : ""
        sourceSize: Qt.size(2 * root.width, 2 * root.height)
        asynchronous: true
        fillMode: Image.PreserveAspectCrop
    }
}
