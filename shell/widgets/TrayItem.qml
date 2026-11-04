import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets

// Tray icon: left click activates, middle click secondary-activates,
// right click opens the item's menu.
Item {
    id: root

    required property SystemTrayItem item

    implicitWidth: 16
    implicitHeight: 16

    IconImage {
        anchors.fill: parent
        source: root.item.icon
        asynchronous: true
    }

    MouseArea {
        anchors.fill: parent
        anchors.margins: -4
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        onClicked: mouse => {
            if (mouse.button === Qt.LeftButton && !root.item.onlyMenu)
                root.item.activate();
            else if (mouse.button === Qt.MiddleButton)
                root.item.secondaryActivate();
            else if (root.item.hasMenu)
                menu.open();
        }
    }

    // qmllint disable incompatible-type
    QsMenuAnchor {
        id: menu

        menu: root.item.menu
        anchor.item: root
        anchor.edges: Edges.Bottom
        anchor.gravity: Edges.Bottom
    }
    // qmllint enable incompatible-type
}
