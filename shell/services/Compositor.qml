pragma Singleton

import QtQuick
import Quickshell

// The one place that knows which compositor runs. Everything else asks this file
// for workspaces and their window counts, the keyboard layout, the focused
// output, which outputs show a fullscreen window, whether an output had a
// window focused before the island, to focus an output (and
// give the focus back to one) or an empty workspace, to switch the layout, to power the monitors
// off and on and to log out; the backends (Niri, HyprlandIpc) are used only
// here.
//
// Workspace: { id, index, name, output, active, focused, urgent, empty }
// id is what focusWorkspace takes, index the order on its output, output the
// output name as in ShellScreen.name; empty: no window on it.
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

    // Whether the output had a window focused before the island took the
    // keyboard (where a clipboard paste goes; the island's own focus doesn't
    // count). niri: the window it remembers there is still open and on it
    // (none after a switch to an empty workspace). Hyprland and no
    // compositor: true, not known.
    function hasWindow(output: string): bool {
        return backend === "niri" ? Niri.hasWindow(output) : true;
    }

    // Workspaces of one output, in the compositor's order: the ones the dots
    // show (workspaces.empty false leaves out the empty ones, except the
    // active one)
    // Each keeps `place`: its 1-based position among ALL of the output's
    // workspaces (niri's idx), also when empty ones are left out
    function workspacesOn(output: string): var {
        const all = Settings.workspaces.empty;
        return workspaces.filter(ws => ws.output === output).sort((a, b) => a.index - b.index).map((ws, i) => Object.assign({}, ws, {
                place: i + 1
            })).filter(ws => all || ws.active || !ws.empty);
    }

    // Workspace id -> how many windows it holds (absent: none). Reassigned
    // only when a count changes (a window opens, closes or moves), not on a
    // title or focus change.
    property var windowCounts: ({})
    readonly property var backendCounts: backend === "niri" ? Niri.windowCounts : backend === "hyprland" ? HyprlandIpc.windowCounts : ({})

    function windowCount(id: var): int {
        return windowCounts[id] ?? 0;
    }

    function sameCounts(a: var, b: var): bool {
        const keys = Object.keys(a);
        return keys.length === Object.keys(b).length && keys.every(k => a[k] === b[k]);
    }

    onBackendCountsChanged: {
        if (!sameCounts(backendCounts, windowCounts))
            windowCounts = backendCounts;
    }

    // The keyboard layouts: how many, the active one's index, its name
    // ("English (US)") and short name ("EN": niri's names through Xkb,
    // Hyprland's layout codes)
    readonly property int layoutCount: backend === "niri" ? Niri.layoutNames.length : backend === "hyprland" ? HyprlandIpc.layoutCodes.length : 0
    readonly property int layoutIndex: backend === "niri" ? Niri.layoutIndex : backend === "hyprland" ? HyprlandIpc.layoutIndex : 0
    readonly property string layoutName: backend === "niri" ? (Niri.layoutNames[Niri.layoutIndex] ?? "") : backend === "hyprland" ? HyprlandIpc.layoutName : ""
    readonly property string layoutShort: backend === "niri" ? Xkb.shortName(layoutName) : backend === "hyprland" ? (HyprlandIpc.layoutCodes[HyprlandIpc.layoutIndex] ?? "").toUpperCase() : ""

    // The active layout changed (a key, a click on the bar's layout part);
    // not when the layouts are read again or the compositor reconnects
    signal layoutSwitched

    // step 1: the next layout, -1: the previous one
    function switchLayout(step: int): void {
        if (backend === "niri")
            Niri.switchLayout(step);
        else if (backend === "hyprland")
            HyprlandIpc.switchLayout(step);
    }

    Connections {
        target: root.backend === "niri" ? Niri : null

        function onLayoutSwitched(): void {
            root.layoutSwitched();
        }
    }

    Connections {
        target: root.backend === "hyprland" ? HyprlandIpc : null

        function onLayoutSwitched(): void {
            root.layoutSwitched();
        }
    }

    function focusWorkspace(id: var): void {
        if (backend === "niri")
            Niri.focusWorkspace(id);
        else if (backend === "hyprland")
            HyprlandIpc.focusWorkspace(id);
    }

    // Focuses the workspace before (-1) or after (1) the active one among
    // `output`'s dots (workspacesOn); nothing past either end. The bar's
    // dots and the side strip scroll through it.
    function stepWorkspace(output: string, step: int): void {
        const all = workspacesOn(output);
        const i = all.findIndex(ws => ws.active);
        const j = i + step;
        if (i >= 0 && j >= 0 && j < all.length)
            focusWorkspace(all[j].id);
    }

    // Focuses an empty workspace for the window about to open (the
    // launcher's Shift+Enter), on the output restoreFocus is moving the
    // focus back to, else on the focused one. niri: that output's unnamed
    // empty workspace with the highest index (niri keeps one at the end),
    // by id; nothing when there is none. Hyprland: `workspace emptym` after
    // focusing that monitor (untested). Sent before the launch: niri puts a
    // new window on the output and workspace focused at its first configure.
    function focusEmptyWorkspace(): void {
        const output = restoreTarget !== "" ? restoreTarget : focusedOutput;
        if (backend === "niri") {
            const ws = emptyWorkspaceOn(output);
            if (ws)
                Niri.focusWorkspace(ws.id);
        } else if (backend === "hyprland") {
            HyprlandIpc.focusEmptyWorkspace(output);
        }
    }

    // The unnamed empty workspace with the highest index on `output`, or null
    function emptyWorkspaceOn(output: string): var {
        return workspaces.filter(ws => ws.output === output && ws.name === "" && ws.empty).sort((a, b) => b.index - a.index)[0] ?? null;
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
    // waits for it (the clipboard module).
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
        windowCounts = backendCounts;
        if (backend === "")
            console.warn("compositor: neither niri nor Hyprland found, no workspaces");
    }
}
