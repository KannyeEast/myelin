pragma Singleton

import QtQuick
import Quickshell

// The one place that knows which compositor runs. Everything else asks this file
// for workspaces, the focused output, which outputs show a fullscreen window,
// to focus an output and to log out; the backends (Niri, HyprlandIpc) are used
// only here.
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

    // Name of the output that has the keyboard focus, as in ShellScreen.name;
    // "" when unknown
    readonly property string focusedOutput: backend === "niri" ? Niri.focusedOutput : backend === "hyprland" ? HyprlandIpc.focusedOutput : ""

    // Names of the outputs that show a fullscreen window right now (niri: the
    // window last focused there; Hyprland: the active workspace has one)
    readonly property var fullscreenOutputs: backend === "niri" ? Niri.fullscreenOutputs : backend === "hyprland" ? HyprlandIpc.fullscreenOutputs : []

    function fullscreenOn(output: string): bool {
        return fullscreenOutputs.includes(output);
    }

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

    // Moves the keyboard focus to an output (by name)
    function focusOutput(name: string): void {
        if (backend === "niri")
            Niri.focusOutput(name);
        else if (backend === "hyprland")
            HyprlandIpc.focusOutput(name);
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
