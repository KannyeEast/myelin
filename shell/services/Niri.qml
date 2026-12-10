pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// niri backend of Compositor, over niri's IPC socket ($NIRI_SOCKET); nothing
// else uses it.
// raw: niri's own workspace objects { id, idx, name, output, is_active, is_focused, is_urgent }
Singleton {
    id: root

    readonly property bool available: socketPath !== ""
    readonly property bool connected: events.connected
    property var raw: []
    // In the shape Compositor expects
    readonly property var workspaces: raw.map(ws => ({
                id: ws.id,
                index: ws.idx,
                name: ws.name ?? "",
                output: ws.output ?? "",
                active: ws.is_active,
                focused: ws.is_focused,
                urgent: ws.is_urgent
            }))

    // Only one workspace across all outputs is focused; its output is the focused one
    readonly property string focusedOutput: raw.find(ws => ws.is_focused)?.output ?? ""

    readonly property string socketPath: Quickshell.env("NIRI_SOCKET") ?? ""

    function focusWorkspace(id: int): void {
        send({ Action: { FocusWorkspace: { reference: { Id: id } } } });
    }

    function focusOutput(name: string): void {
        send({ Action: { FocusMonitor: { output: name } } });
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
            raw = event.WorkspacesChanged.workspaces;
        } else if (event.WorkspaceActivated) {
            const { id, focused } = event.WorkspaceActivated;
            const target = raw.find(ws => ws.id === id);
            if (!target)
                return;
            raw = raw.map(ws => Object.assign({}, ws, {
                is_active: ws.output === target.output ? ws.id === id : ws.is_active,
                is_focused: focused ? ws.id === id : ws.is_focused
            }));
        } else if (event.WorkspaceUrgencyChanged) {
            const { id, urgent } = event.WorkspaceUrgencyChanged;
            raw = raw.map(ws => ws.id === id ? Object.assign({}, ws, { is_urgent: urgent }) : ws);
        }
    }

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
