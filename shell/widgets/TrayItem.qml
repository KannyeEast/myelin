import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets

import qs.island

// Tray icon: left click activates, middle click secondary-activates,
// right click opens the item's menu. The island stays open while the menu is.
// Hovered, it names the app and its tooltip's first line in the caption slot.
Item {
    id: root

    required property SystemTrayItem item

    implicitWidth: 16
    implicitHeight: 16

    // A tooltip text as plain text, its first line only (the tooltip's
    // description may hold a little HTML)
    function firstLine(text: string): string {
        const plain = text.replace(/<br\s*\/?>|<\/p>|<\/div>/gi, "\n").replace(/<[^>]*>/g, "").replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, "\"").replace(/&#39;|&apos;/g, "'").replace(/&nbsp;/g, " ").replace(/&amp;/g, "&");
        return plain.split("\n").map(line => line.trim()).find(line => line !== "") ?? "";
    }

    // The app's title, and its tooltip's description; without one, a
    // tooltip title that says more than the app's
    function detailOf(name: string, tooltipTitle: string, description: string): string {
        const line = firstLine(description);
        if (line !== "")
            return line;
        const titleLine = firstLine(tooltipTitle);
        return titleLine !== name ? titleLine : "";
    }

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

    HoverHandler {
        id: hover

        // Like the click area
        margin: 4
    }

    CaptionSource {
        id: caption

        hovered: hover.hovered
        icon: root.item.icon
        name: root.item.title || root.firstLine(root.item.tooltipTitle) || root.item.id
        detail: root.detailOf(caption.name, root.item.tooltipTitle, root.item.tooltipDescription)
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
