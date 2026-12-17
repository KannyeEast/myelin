import QtQuick
import Quickshell
import Quickshell.Wayland

import qs.services
import qs.theme

// The island's layer surface on the main monitor: the output's full width,
// as tall as the island's largest state (Theme.surfaceHeight). Its size
// changes only with the output or the settings; only the island inside it
// moves, and only the island takes input.
// qmllint disable uncreatable-type
PanelWindow {
    // qmllint enable uncreatable-type
    id: root

    anchors.top: true
    anchors.left: true
    anchors.right: true
    implicitHeight: Theme.surfaceHeight
    color: "transparent"

    // The output's size, for the sizes Theme takes from it (bar and peek
    // limits, the tallest panel, this surface's height)
    Binding {
        target: Theme
        property: "outputWidth"
        // qmllint disable missing-property
        value: root.screen ? root.screen.width : 0
        // qmllint enable missing-property
    }
    Binding {
        target: Theme
        property: "outputHeight"
        // qmllint disable missing-property
        value: root.screen ? root.screen.height : 0
        // qmllint enable missing-property
    }

    // Reserves nothing and always sits at the screen edge; everything hovers over windows
    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "myelin"
    // A pinned state takes the keyboard (Escape, typing); niri and Hyprland
    // binds still fire. Rest, a peek and the hover-opened bar leave it alone,
    // and so does a panel while a window it opened has the keyboard
    // (body.lendsKeyboard: a file chooser).
    WlrLayershell.keyboardFocus: !body.lendsKeyboard && (IslandState.pinned || body.wantsKeyboard) ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // Empty while hidden over a fullscreen window: no notch to hover or
    // click; and while lending the keyboard (see hitArea)
    mask: Region {
        item: IslandState.hidden || body.lendsKeyboard ? null : hitArea
    }

    // A pinned state closes on its own once the pointer is off the island,
    // unless something there still waits for the user: a text field, a peek
    // source's request (Peeks.holdsIsland), an open tray menu, a window the
    // panel opened (body.lendsKeyboard). Never with island.closeDelay 0.
    readonly property bool autoClose: Settings.islandCloseDelay > 0 && IslandState.pinned && !hover.hovered && !body.wantsKeyboard && !body.lendsKeyboard && !Peeks.holdsIsland && !IslandState.trayMenuOpen

    // The island with its panel, plus the gap above it when it floats, so the
    // pointer can come from the top edge without leaving it. While the panel
    // lends the keyboard to a window it opened (body.lendsKeyboard: a file
    // chooser, which may open under the island) the island is out of its
    // way: not drawn (opacity 0, not `visible`, which would take the focus
    // from a form's field), no input (mask) and no keyboard. The surface
    // stays mapped and IslandState doesn't change: the panel stays open
    // with its form and shows again as it was when the window closes.
    Item {
        id: hitArea

        anchors.horizontalCenter: parent.horizontalCenter
        opacity: body.lendsKeyboard ? 0 : 1
        // The header or the dock's lip, whichever is wider (IslandShape
        // keeps the lip inside the header, also when a latched panel is
        // wider than a bar that narrowed while it was open)
        width: Math.max(body.width, body.drawerWidth)
        height: body.y + body.extent

        HoverHandler {
            id: hover
        }

        IslandBody {
            id: body

            anchors.horizontalCenter: parent.horizontalCenter
            // qmllint disable missing-property
            output: root.screen ? root.screen.name : ""
            // qmllint enable missing-property
        }
    }

    // A click anywhere else on this monitor closes a pinned state; the hole
    // keeps the island itself clickable. The surface spans the monitor's
    // width from its top-left corner, so the hit area is at the same place
    // in both.
    ClickCatcher {
        screen: root.screen
        holeX: Math.floor(hitArea.x)
        holeY: hitArea.y
        holeWidth: hitArea.width
        holeHeight: hitArea.height
    }

    // The same hit area for the idle dim's hole (IdleCountdown)
    Binding {
        target: IslandState
        property: "hitRect"
        value: Qt.rect(Math.floor(hitArea.x), hitArea.y, hitArea.width, hitArea.height)
    }

    // Hovering the notch opens the bar (island.hover.open); leaving closes it
    // if hover opened it. A peek under the pointer stays as it is (so a click
    // on it lands) and waits until the pointer leaves. Not while hidden: a
    // peek over a fullscreen window that ended under the pointer would open
    // the bar.
    Timer {
        id: hoverOpen
        interval: Settings.hover.delay
        onTriggered: if (Settings.hover.open && hover.hovered && IslandState.mode === "rest" && !IslandState.hidden)
            IslandState.open("bar", true)
    }

    Timer {
        id: hoverClose
        interval: Settings.hover.leave
        onTriggered: if (!hover.hovered && IslandState.hoverOpened && !IslandState.trayMenuOpen)
            IslandState.close()
    }

    Timer {
        id: autoCloseTimer
        interval: Settings.islandCloseDelay
        running: root.autoClose
        onTriggered: IslandState.close()
    }

    Connections {
        target: hover

        function onHoveredChanged(): void {
            IslandState.holdPeek(hover.hovered);
            if (hover.hovered) {
                hoverClose.stop();
                hoverOpen.restart();
            } else {
                hoverOpen.stop();
                hoverClose.restart();
            }
        }
    }

    Connections {
        target: IslandState

        // Another state opened while the timer runs (keybind sound, then
        // keybind power): the new one gets the full delay
        function onModeChanged(): void {
            if (autoCloseTimer.running)
                autoCloseTimer.restart();
        }

        // A tray menu closed with the pointer elsewhere: the hover-opened bar
        // closes as if the pointer had just left
        function onTrayMenuOpenChanged(): void {
            if (!IslandState.trayMenuOpen && !hover.hovered)
                hoverClose.restart();
        }
    }
}
