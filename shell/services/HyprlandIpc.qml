pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland

// Hyprland backend of Compositor, over Quickshell.Hyprland; nothing else uses it.
// Untested on a live Hyprland session, only linted.
//
// Workspaces are keyed by name: since Hyprland 0.57 the id of every named
// workspace is -1.
Singleton {
    // Special (scratchpad) workspaces are not shown. Hyprland.workspaces keeps
    // its values sorted by id, so the position is the order.
    readonly property var workspaces: Hyprland.workspaces.values.filter(ws => !ws.name.startsWith("special:")).map((ws, i) => ({
                id: ws.name,
                index: i,
                name: ws.name,
                // HyprlandMonitor.name is the connector name, same as ShellScreen.name
                output: ws.monitor ? ws.monitor.name : "",
                active: ws.active,
                focused: ws.focused,
                urgent: ws.urgent
            }))

    // HyprlandMonitor.name is the connector name, same as ShellScreen.name
    readonly property string focusedOutput: Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : ""

    // Names of the outputs whose active workspace shows a fullscreen window;
    // Hyprland keeps that per workspace, whatever has the focus
    readonly property var fullscreenOutputs: Hyprland.monitors.values.filter(m => m.activeWorkspace?.hasFullscreen ?? false).map(m => m.name)

    // activate() picks the dispatcher syntax for a Lua or a classic config.
    function focusWorkspace(id: var): void {
        const target = Hyprland.workspaces.values.find(ws => ws.name === id);
        if (target)
            target.activate();
    }

    // The Lua form follows Quickshell's own hl.dsp.focus call for workspaces
    // (HyprlandWorkspace::activate); not checked against Hyprland's Lua API
    function focusOutput(name: string): void {
        if (Hyprland.usingLua)
            Hyprland.dispatch(`hl.dsp.focus({ monitor = "${name.replace(/["\\]/g, "\\$&")}" })`);
        else
            Hyprland.dispatch("focusmonitor " + name);
    }

    // The Lua form is a guess after the forms above, not checked against
    // Hyprland's Lua API
    function powerOffMonitors(): void {
        Hyprland.dispatch(Hyprland.usingLua ? 'hl.dsp.dpms({ action = "off" })' : "dpms off");
    }

    function powerOnMonitors(): void {
        Hyprland.dispatch(Hyprland.usingLua ? 'hl.dsp.dpms({ action = "on" })' : "dpms on");
    }

    // A Lua config takes Lua dispatchers (as activate() does); a classic one
    // the plain name
    function quit(): void {
        Hyprland.dispatch(Hyprland.usingLua ? "hl.dsp.exit()" : "exit");
    }
}
