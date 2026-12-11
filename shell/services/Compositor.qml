pragma Singleton

import QtQuick
import Quickshell

// The one place that knows which compositor runs. Everything else asks this file
// for workspaces, the focused output, which outputs show a fullscreen window,
// to focus an output (and give the focus back to one) and to log out; the
// backends (Niri, HyprlandIpc) are used only here.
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
    // The focused output when restoreFocus was called
    property string restoreFrom: ""

    // Moves the keyboard focus back to the output `name` (after the island took
    // it), unless the focus leaves the current output within the next moment.
    // The check waits because a click that closes the island reaches the shell
    // before the compositor's report that the click focused another output
    // (niri writes its IPC events from a separate task, so they can arrive
    // after the Wayland ones of the same cycle): checked at once, the
    // move would pull the focus (and the cursor) away from where the user
    // clicked.
    function restoreFocus(name: string): void {
        restoreTarget = name;
        restoreFrom = focusedOutput;
        restoreTimeout.stop();
        restoreCheck.restart();
    }

    // The island was pinned again while a restore was under way: drop it.
    // Returns whether the move had already been sent (the caller then takes
    // the focus back, since the compositor may not have reported it yet).
    function cancelRestore(): bool {
        const sent = restoreTimeout.running;
        restoreCheck.stop();
        restoreTimeout.stop();
        restoreTarget = "";
        return sent;
    }

    onFocusedOutputChanged: {
        if (restoreTarget !== "" && focusedOutput === restoreTarget) {
            restoreCheck.stop();
            restoreTimeout.stop();
            restoreTarget = "";
        }
    }

    // 100 ms: the focus report comes from the same compositor cycle as the click
    Timer {
        id: restoreCheck

        interval: 100
        onTriggered: {
            if (root.focusedOutput !== root.restoreFrom) {
                root.restoreTarget = "";
                return;
            }
            root.focusOutput(root.restoreTarget);
            restoreTimeout.restart();
        }
    }

    // The compositor never reported the focus on the target (the output went
    // away meanwhile, or the request failed): a paste waits no longer
    Timer {
        id: restoreTimeout

        interval: 1000
        onTriggered: root.restoreTarget = ""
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
