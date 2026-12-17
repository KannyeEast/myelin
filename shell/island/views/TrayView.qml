pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets

import qs.controls
import qs.island
import qs.patterns
import qs.services
import qs.theme

// Tray: the tray items the bar has no room for (its +n chip opens this;
// with no tray on the bar, all of them), one row each with the app's icon
// and name. A click closes the island, then activates the item (an item
// that is only a menu opens its menu instead); a middle click closes, then
// secondary-activates; a right click or the row's menu button opens the
// item's own menu (the island stays open under it, like under the bar's
// tray menus). Items come as they are (var): Tray.qml answers what they are.
PanelView {
    id: root

    readonly property var items: Tray.shown.slice(IslandState.barFoldCount)
    // Height for the list: the panel's maximum less its padding
    readonly property real listRoom: Theme.panelMaxHeight - 2 * padding

    EmptyState {
        visible: root.items.length === 0
        text: "Nothing hidden in the tray"
    }

    ListView {
        id: list

        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(contentHeight, root.listRoom)
        visible: root.items.length > 0
        clip: true
        spacing: Theme.rowGap
        boundsBehavior: Flickable.StopAtBounds

        // Rows stay while the list changes, so an open menu stays open
        model: ScriptModel {
            values: root.items
        }

        ScrollFade {
            flick: list
        }

        delegate: ItemRow {
            id: row

            required property var modelData

            // The island closes first, then the app acts (a window it
            // raises gets the focus back from the island)
            function activate(): void {
                IslandState.close();
                modelData.activate();
            }
            function secondaryActivate(): void {
                IslandState.close();
                modelData.secondaryActivate();
            }
            function openMenu(): void {
                if (modelData.hasMenu)
                    menu.open();
            }

            width: list.width
            title: Tray.nameOf(modelData)
            onClicked: modelData.onlyMenu ? openMenu() : activate()
            onSecondaryClicked: button => button === Qt.MiddleButton ? secondaryActivate() : openMenu()

            lead: IconImage {
                implicitSize: Theme.trayIconSize
                source: row.modelData.icon
                asynchronous: true
            }

            // Asks for attention: the accent dot, as on the bar
            tag: Rectangle {
                visible: Tray.needsAttention(row.modelData)
                implicitWidth: Theme.attentionDot
                implicitHeight: Theme.attentionDot
                radius: Theme.attentionDot / 2
                color: Theme.accentInk
            }

            actions: IconButton {
                visible: row.modelData.hasMenu
                icon: Icons.ellipsis
                name: "Menu"
                onClicked: row.openMenu()
            }

            // A row that goes away with its menu open doesn't hold the island
            Component.onDestruction: if (menu.visible)
                IslandState.trayMenuOpen = false

            // qmllint disable incompatible-type
            QsMenuAnchor {
                id: menu

                menu: row.modelData.menu
                // Under the row's right end, where its menu button is
                anchor.item: row
                anchor.edges: Edges.Bottom | Edges.Right
                anchor.gravity: Edges.Bottom | Edges.Left

                onVisibleChanged: IslandState.trayMenuOpen = visible
            }
            // qmllint enable incompatible-type
        }
    }
}
