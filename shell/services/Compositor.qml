pragma Singleton

import QtQuick
import Quickshell

// The one place that knows which compositor runs. Everything else asks this file
// for workspaces and to log out; the backends (Niri, HyprlandIpc) are used only
// here.
//
// Workspace: { id, index, name, output, active, focused, urgent }
// id is what focusWorkspace takes, index the order on its output, output the
// output name as in ShellScreen.name.
Singleton {
    id: root

    readonly property string backend: (Quickshell.env("NIRI_SOCKET") ?? "") !== "" ? "niri" : (Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") ?? "") !== "" ? "hyprland" : ""

    // Singletons are created on first access, so the conditional keeps the unused
    // backend (and its IPC connection) from starting at all.
    readonly property var workspaces: backend === "niri" ? Niri.workspaces : backend === "hyprland" ? HyprlandIpc.workspaces : []

    // Workspaces of one output, in the compositor's order
    function workspacesOn(output: string): var {
        return workspaces.filter(ws => ws.output === output).sort((a, b) => a.index - b.index);
    }

    function focusWorkspace(id: var): void {
        if (backend === "niri")
            Niri.focusWorkspace(id);
        else if (backend === "hyprland")
            HyprlandIpc.focusWorkspace(id);
    }

    // Ends the compositor session (log out)
    function quit(): void {
        if (backend === "niri")
            Niri.quit();
        else if (backend === "hyprland")
            HyprlandIpc.quit();
    }

    Component.onCompleted: {
        if (backend === "")
            console.warn("compositor: neither niri nor Hyprland found, no workspaces");
    }
}
