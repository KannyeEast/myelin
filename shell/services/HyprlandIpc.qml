pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

// Hyprland backend of Compositor, over Quickshell.Hyprland and, for the
// keyboard layouts, Hyprland's request socket; nothing else uses it.
// Untested on a live Hyprland session, only linted.
//
// Workspaces are keyed by name: since Hyprland 0.57 the id of every named
// workspace is -1.
Singleton {
    id: root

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
                urgent: ws.urgent,
                empty: (windowCounts[ws.name] ?? 0) === 0
            }))

    // Workspace name -> how many windows it holds (Quickshell's toplevels
    // per workspace, live)
    readonly property var windowCounts: {
        const counts = {};
        for (const ws of Hyprland.workspaces.values) {
            const n = ws.toplevels.values.length;
            if (n > 0)
                counts[ws.name] = n;
        }
        return counts;
    }

    // The main keyboard's layouts, read from `j/devices`: its name, the
    // layout codes ("us", "de"), the active one's index and name
    // (active_keymap, "English (US)")
    property string keyboard: ""
    property var layoutCodes: []
    property int layoutIndex: 0
    property string layoutName: ""
    // The main keyboard's layout changed (its activelayout event); not on
    // the first read or a config reload
    signal layoutSwitched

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

    // The first empty workspace on the monitor `output` (focused first; ""
    // keeps the focused one). Untested; the Lua form is a guess after
    // focusOutput's, not checked against Hyprland's Lua API.
    function focusEmptyWorkspace(output: string): void {
        if (output !== "")
            focusOutput(output);
        Hyprland.dispatch(Hyprland.usingLua ? 'hl.dsp.focus({ workspace = "emptym" })' : "workspace emptym");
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

    // step 1: the next layout, -1: the previous one, on the main keyboard
    // (switchxkblayout is a request, not a dispatcher: the same with Lua)
    function switchLayout(step: int): void {
        if (keyboard !== "")
            request(`switchxkblayout ${keyboard} ${step > 0 ? "next" : "prev"}`, false);
    }

    // Reads the main keyboard's layouts again; `switched`: after its
    // activelayout event, so a new index is a switch
    function readLayouts(switched: bool): void {
        request("j/devices", switched);
    }

    // The reply to `j/devices`: Hyprland writes `"active_layout_index": none`
    // (not JSON) when it has no index
    function readDevices(text: string, switched: bool): void {
        let devices;
        try {
            devices = JSON.parse(text.replace(/"active_layout_index": none/g, '"active_layout_index": null'));
        } catch (e) {
            console.warn("hyprland: bad devices reply:", text.substring(0, 200));
            return;
        }
        const kb = (devices.keyboards ?? []).find(k => k.main) ?? null;
        if (!kb)
            return;
        const index = kb.active_layout_index ?? 0;
        const changed = index !== layoutIndex;
        keyboard = kb.name;
        layoutCodes = kb.layout === "" ? [] : kb.layout.split(",");
        layoutName = kb.active_keymap ?? "";
        layoutIndex = index;
        if (switched && changed)
            layoutSwitched();
    }

    // Requests over Hyprland's request socket, one per connection (Hyprland
    // answers and closes), in order. `switched` goes to readDevices.
    function request(text: string, switched: bool): void {
        const idle = requests.queue.length === 0;
        requests.queue = requests.queue.concat([
            {
                text,
                switched
            }
        ]);
        if (idle)
            requests.connected = true;
    }

    function answered(req: var, reply: string): void {
        if (req.text === "j/devices")
            readDevices(reply, req.switched);
        else if (reply.trim() !== "ok")
            console.warn("hyprland:", req.text, "failed:", reply.trim());
    }

    Socket {
        id: requests

        // { text, switched } each, the one being answered first
        property var queue: []
        property string reply: ""

        path: Hyprland.requestSocketPath
        onConnectedChanged: {
            if (connected) {
                reply = "";
                write(queue[0].text);
                flush();
            } else if (queue.length > 0) {
                const req = queue[0];
                queue = queue.slice(1);
                root.answered(req, reply);
                if (queue.length > 0)
                    connected = true;
            }
        }
        // Hyprland answers once and closes the connection: Quickshell logs that
        // close as a "Socket error ... PeerClosedError" warning on every
        // request (expected, harmless); only an error while not connected,
        // with requests waiting, is a real failure
        onError: {
            if (!connected && queue.length > 0) {
                console.warn("hyprland: request socket failed, dropped:", queue.map(q => q.text).join("; "));
                queue = [];
            }
        }

        // Every chunk as it comes; the reply is complete when Hyprland
        // closes the connection
        parser: SplitParser {
            splitMarker: ""
            onRead: data => requests.reply += data
        }
    }

    // Only the main keyboard's layout is the bar's; the event's layout name
    // may hold commas, so it is split into two fields only
    Connections {
        target: Hyprland

        function onRawEvent(event: HyprlandEvent): void {
            if (event.name === "activelayout") {
                const args = event.parse(2);
                if (args[0] === root.keyboard)
                    root.readLayouts(true);
            } else if (event.name === "configreloaded") {
                root.readLayouts(false);
            }
        }
    }

    Component.onCompleted: readLayouts(false)
}
