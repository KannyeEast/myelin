import QtQuick
import Quickshell
import Quickshell.Wayland

import qs.services
import qs.theme

// The island's layer surface on the main monitor. The surface keeps one fixed
// size; only the island inside it moves, and only the island takes input.
// qmllint disable uncreatable-type
PanelWindow {
    // qmllint enable uncreatable-type
    id: root

    anchors.top: true
    implicitWidth: Theme.surfaceWidth
    implicitHeight: Theme.surfaceHeight
    color: "transparent"

    // Reserves nothing and always sits at the screen edge; everything hovers over windows
    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "myelin"
    // A pinned state takes the keyboard (Escape, typing); niri and Hyprland
    // binds still fire. Rest, a peek and the hover-opened bar leave it alone.
    WlrLayershell.keyboardFocus: IslandState.pinned || body.wantsKeyboard ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // Empty while hidden over a fullscreen window: no notch to hover or click
    mask: Region {
        item: IslandState.hidden ? null : hitArea
    }

    // A pinned state closes on its own once the pointer is off the island,
    // unless something there still waits for the user: a text field, a
    // Bluetooth pairing prompt, an open tray menu
    readonly property bool autoClose: IslandState.pinned && !hover.hovered && !body.wantsKeyboard && Bluez.requestKind === "" && !IslandState.trayMenuOpen

    // The island with its panel, plus the gap above it when it floats, so the
    // pointer can come from the top edge without leaving it
    Item {
        id: hitArea

        anchors.horizontalCenter: parent.horizontalCenter
        width: body.width
        height: body.y + body.extent

        HoverHandler {
            id: hover
        }

        IslandBody {
            id: body
            // qmllint disable missing-property
            output: root.screen ? root.screen.name : ""
            // qmllint enable missing-property
        }
    }

    // A click anywhere else on this monitor closes a pinned state; the hole
    // keeps the island itself clickable. The surface is centred at the top,
    // so the hole is the hit area moved by the surface's left edge.
    ClickCatcher {
        screen: root.screen
        // qmllint disable missing-property
        holeX: Math.floor(((root.screen ? root.screen.width : 0) - Theme.surfaceWidth) / 2) + hitArea.x
        // qmllint enable missing-property
        holeY: hitArea.y
        holeWidth: hitArea.width
        holeHeight: hitArea.height
    }

    // Hovering the notch opens the bar (island.hover.open); leaving closes it
    // if hover opened it. A peek under the pointer stays as it is (so a click
    // on it lands) and waits until the pointer leaves. Not while hidden: a
    // peek over a fullscreen window that ended under the pointer would open
    // the bar.
    Timer {
        id: hoverOpen
        interval: Settings.hover.openDelay
        onTriggered: if (Settings.hover.open && hover.hovered && IslandState.mode === "rest" && !IslandState.hidden)
            IslandState.open("bar", true)
    }

    Timer {
        id: hoverClose
        interval: Settings.hover.closeDelay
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
