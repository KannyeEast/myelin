import QtQuick
import Quickshell
import Quickshell.Wayland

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
    WlrLayershell.keyboardFocus: body.wantsKeyboard ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    mask: Region {
        item: hitArea
    }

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

    // Hovering the notch opens the bar; leaving closes it if hover opened it
    Timer {
        id: hoverOpen
        interval: Theme.hoverOpenDelay
        onTriggered: if (hover.hovered && IslandState.mode === "rest")
            IslandState.open("bar", true)
    }

    Timer {
        id: hoverClose
        interval: Theme.hoverCloseDelay
        onTriggered: if (!hover.hovered && IslandState.hoverOpened)
            IslandState.close()
    }

    Connections {
        target: hover

        function onHoveredChanged(): void {
            if (hover.hovered) {
                hoverClose.stop();
                hoverOpen.restart();
            } else {
                hoverOpen.stop();
                hoverClose.restart();
            }
        }
    }
}
