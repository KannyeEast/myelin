import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets

import qs.island
import qs.services
import qs.theme

// Tray icon: left click activates, middle click secondary-activates,
// right click opens the item's menu, the wheel goes to the item (SNI
// Scroll). The island stays open while the menu is. Hovered, it names the
// app and its tooltip's first line in the caption slot. With bar.tray.tint
// "accent" (default) or "mono" it is drawn in `tint`, the accent or inkDim
// (desaturated, then coloured), in its own colours under the pointer and
// while it asks for attention; an item asking for attention also has an
// accent dot under it. Tray.qml answers what the item is (needsAttention,
// nameOf, detailOf), so this file needs no SystemTray enum.
Item {
    id: root

    required property SystemTrayItem item
    // The colour it is drawn in while tinted (the tray part's)
    required property color tint

    readonly property bool attention: Tray.needsAttention(item)
    // Drawn through the effect below. Not with the software renderer (the
    // gallery's offscreen run), which draws no shaders: the effect would
    // leave the icon blank, so it shows in its own colours there.
    readonly property bool tinted: Settings.bar.tray.tint !== "color" && !hover.hovered && !attention && GraphicsInfo.api !== GraphicsInfo.Software

    implicitWidth: Theme.trayIconSize
    implicitHeight: Theme.trayIconSize

    IconImage {
        id: icon

        anchors.fill: parent
        source: root.item.icon
        asynchronous: true
        // While tinted only the effect's source, not drawn itself
        visible: !root.tinted
    }

    // Colourised in the tint colour (colorization alone: MultiEffect applies
    // saturation after it, so saturation -1 turned every tint grey); a
    // sibling of the hidden icon, not a layer.effect
    MultiEffect {
        anchors.fill: icon
        source: icon
        visible: root.tinted
        saturation: 0
        colorization: 1
        colorizationColor: root.tint
    }

    // Asks for attention: an accent dot under the icon
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.bottom
        anchors.topMargin: Theme.gapTight
        visible: root.attention
        width: Theme.attentionDot
        height: width
        radius: width / 2
        color: Theme.accentInk
    }

    MouseArea {
        anchors.fill: parent
        anchors.margins: -Theme.hitMargin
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

    // Each wheel event as it comes, its delta in eighths of a degree (120
    // per notch). A WheelHandler takes one orientation, so one for each.
    WheelHandler {
        target: null
        margin: Theme.hitMargin
        orientation: Qt.Vertical
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => root.item.scroll(event.angleDelta.y, false)
    }
    WheelHandler {
        target: null
        margin: Theme.hitMargin
        orientation: Qt.Horizontal
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => root.item.scroll(event.angleDelta.x, true)
    }

    HoverHandler {
        id: hover

        // Like the click area
        margin: Theme.hitMargin
    }

    CaptionSource {
        hovered: hover.hovered
        icon: root.item.icon
        name: Tray.nameOf(root.item)
        detail: Tray.detailOf(root.item)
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
