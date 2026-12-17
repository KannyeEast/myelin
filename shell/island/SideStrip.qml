import QtQuick
import Quickshell
import Quickshell.Wayland

import qs.lib
import qs.services
import qs.theme
import qs.widgets

// Side monitors: a small notch showing that monitor's workspaces. Reserves
// no space and takes no keyboard. The pointer on a dot grows it (no
// caption: there is no bar to put it in), a click focuses its workspace,
// the wheel steps through them. Unmapped while a fullscreen window covers
// its monitor (island.fullscreen.hide).
//
// `output` is the monitor's name, set by shell.qml from its screen. It is
// read in place of `screen`: setting `visible` creates the window, which
// emits screenChanged on the spot, so a `visible` that read `screen` would
// be a binding loop.
// qmllint disable uncreatable-type
PanelWindow {
    // qmllint enable uncreatable-type
    id: root

    property string output: ""

    anchors.top: true
    implicitWidth: dots.implicitWidth + 2 * Theme.sidePadding
    implicitHeight: Theme.sideHeight
    color: "transparent"
    visible: dots.count > 0 && !(Settings.fullscreenHide && Compositor.fullscreenOn(root.output))

    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "myelin-side"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    // Only the notch takes the pointer (the window is no bigger)
    mask: Region {
        item: strip
    }

    Rectangle {
        id: strip

        anchors.fill: parent
        color: Theme.sideBackground
        bottomLeftRadius: Theme.sideRadius
        bottomRightRadius: Theme.sideRadius

        WorkspaceDots {
            id: dots

            anchors.centerIn: parent
            output: root.output
            dotSize: Theme.sideDotSize
            spacing: Theme.sideDotSpacing
            activeColor: Theme.sideDotActive
            hoverScale: Theme.sideDotHoverScale
            // The dot nearest the pointer, anywhere on the notch
            hovered: hover.hovered ? dots.indexAt(hover.point.position.x - dots.x) : -1
        }

        HoverHandler {
            id: hover
        }

        // The dot nearest the click: the dots are smaller than a pointer's aim
        TapHandler {
            onTapped: eventPoint => {
                const i = dots.indexAt(eventPoint.position.x - dots.x);
                if (i >= 0)
                    Compositor.focusWorkspace(dots.workspaces[i].id);
            }
        }

        // Up: the previous workspace, down: the next. The vertical wheel only.
        WheelHandler {
            target: null
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                const step = notches.step(event);
                if (step !== 0)
                    Compositor.stepWorkspace(root.output, step);
            }
        }

        WheelSteps {
            id: notches

            interval: Theme.workspaceScrollGap
        }
    }
}
