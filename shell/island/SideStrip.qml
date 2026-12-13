import QtQuick
import Quickshell
import Quickshell.Wayland

import qs.services
import qs.theme
import qs.widgets

// Side monitors: a small passive notch showing that monitor's workspaces.
// Reserves no space and takes no input. Unmapped while a fullscreen window
// covers its monitor (island.fullscreen.hide).
// qmllint disable uncreatable-type
PanelWindow {
    // qmllint enable uncreatable-type
    id: root

    anchors.top: true
    implicitWidth: dots.implicitWidth + 2 * Theme.sidePadding
    implicitHeight: Theme.sideHeight
    color: "transparent"
    // qmllint disable missing-property
    visible: dots.count > 0 && !(Settings.fullscreenHide && root.screen && Compositor.fullscreenOn(root.screen.name))
    // qmllint enable missing-property

    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "myelin-side"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    mask: Region {}

    Rectangle {
        anchors.fill: parent
        color: Theme.sideBackground
        bottomLeftRadius: Theme.sideRadius
        bottomRightRadius: Theme.sideRadius

        WorkspaceDots {
            id: dots

            anchors.centerIn: parent
            // qmllint disable missing-property
            output: root.screen ? root.screen.name : ""
            // qmllint enable missing-property
            dotSize: Theme.sideDotSize
            spacing: Theme.sideDotSpacing
            activeColor: Theme.sideDotActive
        }
    }
}
