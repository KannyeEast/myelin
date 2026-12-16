import QtQuick
import Quickshell
import Quickshell.Wayland

// While a state is pinned, a transparent surface over one whole monitor: a
// press on it closes the island, and that press does not reach the window
// below (the next one does). Neither niri nor Hyprland tells a layer surface
// about clicks elsewhere, hence this. The main monitor's catcher leaves a hole
// where the island is; the other monitors' catchers have none. Unmapped at
// rest, so it costs nothing then, and while the open panel lends the
// keyboard to a window it opened (IslandBody.lendsKeyboard: a file
// chooser), which would get no click with a catcher over it.
// qmllint disable uncreatable-type
PanelWindow {
    // qmllint enable uncreatable-type
    id: root

    // The island's hit area in this surface's coordinates; 0 size: no hole
    property int holeX: 0
    property int holeY: 0
    property int holeWidth: 0
    property int holeHeight: 0

    // A press is about to close the island: emitted right before close(), so
    // a handler runs before what reacts to the close (Focus's way back)
    signal closing

    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true
    color: "transparent"
    visible: IslandState.pinned && !(IslandState.body?.lendsKeyboard ?? false)

    exclusionMode: ExclusionMode.Ignore

    // Same layer as the island; with the hole, which one is on top doesn't matter
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "myelin-catcher"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    mask: Region {
        item: area

        Region {
            x: root.holeX
            y: root.holeY
            width: root.holeWidth
            height: root.holeHeight
            intersection: Intersection.Subtract
        }
    }

    MouseArea {
        id: area

        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        // Not while a tray menu is open: the island stays under the menu
        onPressed: {
            if (IslandState.trayMenuOpen)
                return;
            root.closing();
            IslandState.close();
        }
    }
}
