pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// niri backend of Compositor, over niri's IPC socket ($NIRI_SOCKET) and, for
// fullscreen, the focused toplevel (Quickshell.Wayland); nothing else uses it.
// raw: niri's own workspace objects { id, idx, name, output, is_active,
// is_focused, is_urgent, active_window_id }
Singleton {
    id: root

    readonly property bool available: socketPath !== ""
    readonly property bool connected: events.connected
    property var raw: []
    // In the shape Compositor expects. A workspace without an active window
    // has no window at all.
    readonly property var workspaces: raw.map(ws => ({
                id: ws.id,
                index: ws.idx,
                name: ws.name ?? "",
                output: ws.output ?? "",
                active: ws.is_active,
                focused: ws.is_focused,
                urgent: ws.is_urgent,
                empty: ws.active_window_id === null || ws.active_window_id === undefined
            }))

    // The keyboard layouts: niri's names ("English (US)") and the active one
    property var layoutNames: []
    property int layoutIndex: 0
    // The active layout changed (KeyboardLayoutSwitched); not when the
    // layouts themselves change or the event stream (re)connects
    signal layoutSwitched

    // Window id -> its workspace id (null: on none), from the window events.
    // Changed in place: only windowCounts notifies.
    property var windowSpaces: ({})
    // Workspace id -> how many windows it holds (none: absent); reassigned
    // only when a count changes, so a title change notifies no one
    property var windowCounts: ({})

    // Only one workspace across all outputs is focused; its output is the focused one
    readonly property string focusedOutput: raw.find(ws => ws.is_focused)?.output ?? ""

    readonly property string socketPath: Quickshell.env("NIRI_SOCKET") ?? ""

    // Fullscreen per output. niri's IPC has no fullscreen state, the
    // wlr-foreign-toplevel protocol has, but it lists every workspace's windows
    // on their monitor's output, also the hidden ones, so "a fullscreen
    // toplevel on the output" would hide the island over every other
    // workspace. Instead each output remembers the toplevel that last had the
    // keyboard focus on it: the window in front there. A null active toplevel
    // (the island itself took the focus) and focus on another output leave
    // the entry alone; another workspace on the output settles it anew.
    // Focusing a floating window over a fullscreen one counts as not
    // fullscreen.
    property var lastFocused: ({})
    // Outputs whose active workspace changed, until `settle` runs
    property list<string> switched: []

    // Names of the outputs whose remembered toplevel is fullscreen there
    readonly property var fullscreenOutputs: Object.keys(lastFocused).filter(name => front(name)?.fullscreen ?? false)

    // The toplevel remembered for the output `name` if it is still open and
    // on it (the window in front there), else null
    function front(name: string): var {
        const t = lastFocused[name] ?? null;
        // qmllint disable missing-property
        return t && ToplevelManager.toplevels.values.includes(t) && isOn(t, name) ? t : null;
        // qmllint enable missing-property
    }

    // Whether a window had the focus on the output `name` before the island
    // took it: its remembered toplevel (null after a switch to an empty
    // workspace) is still in front there. An output with no entry yet (none
    // focused there since the shell started) counts as having one.
    function hasWindow(name: string): bool {
        return !(name in lastFocused) || front(name) !== null;
    }

    // The toplevel `t` (or null) is on the output `name`
    function isOn(t: var, name: string): bool {
        return t ? t.screens.some(s => s.name === name) : false;
    }

    // Files the active toplevel under every output it is on
    function remember(t: var): void {
        if (!t)
            return;
        const next = Object.assign({}, lastFocused);
        for (const s of t.screens)
            next[s.name] = t;
        lastFocused = next;
    }

    // The outputs in `switched` show another workspace now. Their entry is the
    // active toplevel if it is on them, else nothing. Run a moment after the
    // workspace event: the toplevel's focus comes over the Wayland
    // connection, the workspace over the IPC socket, in either order, and
    // clearing at once would drop a window focused just before the event.
    function settleSwitched(): void {
        const t = ToplevelManager.activeToplevel;
        const next = Object.assign({}, lastFocused);
        for (const name of switched)
            next[name] = isOn(t, name) ? t : null;
        switched = [];
        lastFocused = next;
    }

    // Outputs whose active workspace differs between two raw lists
    function markSwitched(before: var, after: var): void {
        const was = {};
        for (const ws of before) {
            if (ws.is_active)
                was[ws.output] = ws.id;
        }
        const names = switched.slice();
        for (const ws of after) {
            if (ws.is_active && ws.output && was[ws.output] !== ws.id && !names.includes(ws.output))
                names.push(ws.output);
        }
        if (names.length === switched.length)
            return;
        switched = names;
        settle.restart();
    }

    // step 1: the next layout, -1: the previous one (niri wraps around)
    function switchLayout(step: int): void {
        send({ Action: { SwitchLayout: { layout: step > 0 ? "Next" : "Prev" } } });
    }

    // Counts windowSpaces per workspace into windowCounts, when that changes
    function recount(): void {
        const counts = {};
        for (const id of Object.keys(windowSpaces)) {
            const ws = windowSpaces[id];
            if (ws !== null && ws !== undefined)
                counts[ws] = (counts[ws] ?? 0) + 1;
        }
        const keys = Object.keys(counts);
        const old = Object.keys(windowCounts);
        if (keys.length !== old.length || keys.some(k => windowCounts[k] !== counts[k]))
            windowCounts = counts;
    }

    function focusWorkspace(id: int): void {
        send({ Action: { FocusWorkspace: { reference: { Id: id } } } });
    }

    function focusOutput(name: string): void {
        send({ Action: { FocusMonitor: { output: name } } });
    }

    // Also allowed while the session is locked
    function powerOffMonitors(): void {
        send({ Action: { PowerOffMonitors: {} } });
    }

    function powerOnMonitors(): void {
        send({ Action: { PowerOnMonitors: {} } });
    }

    // skip_confirmation: else niri asks again after the click in the power view
    function quit(): void {
        send({ Action: { Quit: { skip_confirmation: true } } });
    }

    function send(request: var): void {
        requests.queue.push(JSON.stringify(request));
        if (requests.connected)
            requests.flushQueue();
        else
            requests.connected = true;
    }

    function handleEvent(event: var): void {
        if (event.WorkspacesChanged) {
            const before = raw;
            raw = event.WorkspacesChanged.workspaces;
            markSwitched(before, raw);
        } else if (event.WorkspaceActivated) {
            const { id, focused } = event.WorkspaceActivated;
            const target = raw.find(ws => ws.id === id);
            if (!target)
                return;
            // Also sent when the focus only moves to another output, whose
            // active workspace stays: markSwitched ignores that
            const before = raw;
            raw = raw.map(ws => Object.assign({}, ws, {
                is_active: ws.output === target.output ? ws.id === id : ws.is_active,
                is_focused: focused ? ws.id === id : ws.is_focused
            }));
            markSwitched(before, raw);
        } else if (event.WorkspaceUrgencyChanged) {
            const { id, urgent } = event.WorkspaceUrgencyChanged;
            raw = raw.map(ws => ws.id === id ? Object.assign({}, ws, { is_urgent: urgent }) : ws);
        } else if (event.WorkspaceActiveWindowChanged) {
            // Only whether a workspace has an active window (any window)
            // matters: the focus moving between its windows changes nothing
            const { workspace_id, active_window_id } = event.WorkspaceActiveWindowChanged;
            const none = active_window_id === null || active_window_id === undefined;
            const target = raw.find(ws => ws.id === workspace_id);
            if (target && (target.active_window_id === null || target.active_window_id === undefined) !== none)
                raw = raw.map(ws => ws.id === workspace_id ? Object.assign({}, ws, { active_window_id }) : ws);
        } else if (event.WindowsChanged) {
            const spaces = {};
            for (const w of event.WindowsChanged.windows)
                spaces[w.id] = w.workspace_id ?? null;
            windowSpaces = spaces;
            recount();
        } else if (event.WindowOpenedOrChanged) {
            // Mostly a title change: nothing to count then
            const w = event.WindowOpenedOrChanged.window;
            const ws = w.workspace_id ?? null;
            if (w.id in windowSpaces && windowSpaces[w.id] === ws)
                return;
            windowSpaces[w.id] = ws;
            recount();
        } else if (event.WindowClosed) {
            const id = event.WindowClosed.id;
            if (!(id in windowSpaces))
                return;
            delete windowSpaces[id];
            recount();
        } else if (event.KeyboardLayoutsChanged) {
            const { names, current_idx } = event.KeyboardLayoutsChanged.keyboard_layouts;
            layoutNames = names;
            layoutIndex = current_idx;
        } else if (event.KeyboardLayoutSwitched) {
            const idx = event.KeyboardLayoutSwitched.idx;
            if (idx === layoutIndex)
                return;
            layoutIndex = idx;
            layoutSwitched();
        }
    }

    // 200 ms: both event streams come from one compositor refresh, so they
    // arrive well within it
    Timer {
        id: settle
        interval: 200
        onTriggered: root.settleSwitched()
    }

    Connections {
        target: ToplevelManager

        function onActiveToplevelChanged(): void {
            root.remember(ToplevelManager.activeToplevel);
        }
    }

    // The focused window moved to another output
    Connections {
        target: ToplevelManager.activeToplevel

        function onScreensChanged(): void {
            root.remember(ToplevelManager.activeToplevel);
        }
    }

    Component.onCompleted: remember(ToplevelManager.activeToplevel)

    // Long-lived connection that streams events
    Socket {
        id: events
        path: root.socketPath
        connected: root.available

        onConnectedChanged: {
            if (connected) {
                write('"EventStream"\n');
                flush();
            } else if (root.available) {
                reconnect.start();
            }
        }
        onError: reconnect.start()

        parser: SplitParser {
            onRead: line => {
                try {
                    root.handleEvent(JSON.parse(line));
                } catch (e) {
                    console.warn("niri: bad event line:", line);
                }
            }
        }
    }

    Timer {
        id: reconnect
        interval: 1000
        onTriggered: events.connected = true
    }

    // Short-lived connection for actions: one request and reply per line
    Socket {
        id: requests

        property list<string> queue: []

        function flushQueue(): void {
            for (const req of queue)
                write(req + "\n");
            queue = [];
            flush();
        }

        path: root.socketPath
        onConnectedChanged: if (connected) flushQueue()

        parser: SplitParser {
            onRead: line => {
                if (line.indexOf('"Err"') !== -1)
                    console.warn("niri: request failed:", line);
            }
        }
    }
}
