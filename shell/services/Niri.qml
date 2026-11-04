pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// niri workspaces over its IPC socket ($NIRI_SOCKET).
// Workspace: { id, idx, name, output, is_active, is_focused, is_urgent }
Singleton {
    id: root

    readonly property bool available: socketPath !== ""
    readonly property bool connected: events.connected
    property var workspaces: []

    readonly property string socketPath: Quickshell.env("NIRI_SOCKET") ?? ""

    // Workspaces of one output, in niri's order
    function workspacesOn(output: string): var {
        return workspaces.filter(ws => ws.output === output).sort((a, b) => a.idx - b.idx);
    }

    function focusWorkspace(id: int): void {
        send({ Action: { FocusWorkspace: { reference: { Id: id } } } });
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
            workspaces = event.WorkspacesChanged.workspaces;
        } else if (event.WorkspaceActivated) {
            const { id, focused } = event.WorkspaceActivated;
            const target = workspaces.find(ws => ws.id === id);
            if (!target)
                return;
            workspaces = workspaces.map(ws => Object.assign({}, ws, {
                is_active: ws.output === target.output ? ws.id === id : ws.is_active,
                is_focused: focused ? ws.id === id : ws.is_focused
            }));
        } else if (event.WorkspaceUrgencyChanged) {
            const { id, urgent } = event.WorkspaceUrgencyChanged;
            workspaces = workspaces.map(ws => ws.id === id ? Object.assign({}, ws, { is_urgent: urgent }) : ws);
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
