import QtQuick
import Quickshell
import Quickshell.Wayland

import qs.theme
import qs.widgets

// Side monitors: a small passive notch showing that monitor's workspaces.
// Reserves no space and takes no input.
// qmllint disable uncreatable-type
PanelWindow {
    // qmllint enable uncreatable-type
    id: root

    anchors.top: true
    implicitWidth: dots.implicitWidth + 2 * Theme.sidePadding
    implicitHeight: Theme.sideHeight
    color: "transparent"
    visible: dots.count > 0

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
            spacing: 4
            activeColor: Theme.sideDotActive
        }
    }
}
