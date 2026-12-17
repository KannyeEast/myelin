import QtQuick

import qs.island
import qs.services
import qs.theme
import qs.widgets

// The workspace dots of the bar's output; a dot focuses its workspace. The
// caption names the dot nearest the pointer.
BarPart {
    id: root

    // The output the bar is on
    required property string output

    // "Workspace 3": the number a compositor names it by (Hyprland's default
    // names), else its place among the output's workspaces (also counting
    // ones workspaces.empty hides); the detail is a named
    // workspace's name and its windows: "2 windows", "1 window", "empty"
    function workspaceName(ws: var, index: int): string {
        const name = ws.name ?? "";
        return "Workspace " + (/^\d+$/.test(name) ? name : (ws.place ?? index + 1));
    }
    function workspaceDetail(ws: var, windows: int): string {
        const name = ws.name ?? "";
        const count = windows === 0 ? "empty" : windows === 1 ? "1 window" : windows + " windows";
        return /^\d+$/.test(name) || name === "" ? count : name + " · " + count;
    }

    shown: dots.count > 0
    implicitWidth: dots.implicitWidth
    implicitHeight: dots.implicitHeight

    WorkspaceDots {
        id: dots

        output: root.output
        interactive: true
        activeWidth: Theme.barDotActiveWidth

        HoverHandler {
            id: dotsHover

            margin: Theme.dotHitMargin
        }

        CaptionSource {
            readonly property int index: dotsHover.hovered ? dots.indexAt(dotsHover.point.position.x) : -1
            readonly property var workspace: index >= 0 ? dots.workspaces[index] ?? null : null

            hovered: workspace !== null
            name: workspace ? root.workspaceName(workspace, index) : ""
            detail: workspace ? root.workspaceDetail(workspace, Compositor.windowCount(workspace.id)) : ""
        }
    }
}
