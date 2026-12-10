import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets

import qs.island

// Tray icon: left click activates, middle click secondary-activates,
// right click opens the item's menu. The island stays open while the menu is.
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

    // An item that goes away with its menu open doesn't hold the island
    Component.onDestruction: if (menu.visible)
        IslandState.trayMenuOpen = false

    // qmllint disable incompatible-type
    QsMenuAnchor {
        id: menu

        menu: root.item.menu
        anchor.item: root
        anchor.edges: Edges.Bottom
        anchor.gravity: Edges.Bottom

        onVisibleChanged: IslandState.trayMenuOpen = visible
    }
    // qmllint enable incompatible-type
}
