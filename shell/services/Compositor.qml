pragma Singleton

import QtQuick
import Quickshell

// The one place that knows which compositor runs. Everything else asks this file
// for workspaces, the focused output, which outputs show a fullscreen window,
// to focus an output (and give the focus back to one), to power the monitors
// off and on and to log out; the backends (Niri, HyprlandIpc) are used only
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

    // The output restoreFocus is moving the keyboard focus back to, until that
    // output has it (or the move gave up); "" when none is under way. A paste
    // waits for it (Clipboard).
    property string restoreTarget: ""

    // Moves the keyboard focus back to the output `name` (after the island took
    // it). Sent at once, while the island still holds the keyboard: niri moves
    // the focus to that output's window as soon as the request arrives, and
    // the island's surface gives up the keyboard only with its next commit,
    // so the island's own output never gets the focus in between (a waiting
    // move showed that output's window focused for a frame or two).
    function restoreFocus(name: string): void {
        restoreTarget = name;
        focusOutput(name);
        restoreTimeout.restart();
    }

    // The island was pinned again while a restore was under way: drop it.
    // Returns whether a move had been sent (the caller then takes the focus
    // back, since the compositor may not have reported it yet).
    function cancelRestore(): bool {
        const sent = restoreTarget !== "";
        restoreTimeout.stop();
        restoreTarget = "";
        return sent;
    }

    onFocusedOutputChanged: {
        if (restoreTarget !== "" && focusedOutput === restoreTarget) {
            restoreTimeout.stop();
            restoreTarget = "";
        }
    }

    // The compositor never reported the focus on the target (the output went
    // away meanwhile, or the request failed): a paste waits no longer
    Timer {
        id: restoreTimeout

        interval: 1000
        onTriggered: root.restoreTarget = ""
    }

    // Powers every monitor off (the idle stage) and on again; niri also
    // powers them on by itself at the next input
    function powerOffMonitors(): void {
        if (backend === "niri")
            Niri.powerOffMonitors();
        else if (backend === "hyprland")
            HyprlandIpc.powerOffMonitors();
    }

    function powerOnMonitors(): void {
        if (backend === "niri")
            Niri.powerOnMonitors();
        else if (backend === "hyprland")
            HyprlandIpc.powerOnMonitors();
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
