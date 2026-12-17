pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

// One entry of server.sources, read every `interval` seconds while the panel
// shows and every server.background seconds while it doesn't (0: not then).
// `result` is what Server.qml merges: { name, kind, state, note, uptime,
// cpu, mem, disk, load (-1: unknown), services, stale }. A failed read keeps
// the last good numbers, marked `stale` (ServerModel.merge shows its
// services as unknown). Its kind's object
// (ServerLocal, ServerCommand, ServerRemote) is made only for that kind;
// nothing runs while `live` is false, and requests under way are dropped
// when it turns false.
Scope {
    id: root

    // The source (ServerModel.normalize)
    required property var src
    property bool live: false
    property bool viewing: false
    property int background: 0

    // The kind's object (ServerLocal, ServerCommand, ServerRemote)
    readonly property var reader: local.item ?? command.item ?? remote.item
    property real lastGood: 0
    property var result: ({
            name: src.name,
            kind: src.kind,
            state: "loading",
            note: "",
            uptime: -1,
            cpu: -1,
            mem: -1,
            disk: -1,
            load: -1,
            services: (src.units ?? []).map(u => ({
                        name: u,
                        state: "unknown"
                    })),
            stale: false
        })

    function poll(): void {
        if (reader)
            reader.poll();
    }

    // A read's result: good ones replace everything, a failure only the
    // state and note
    function take(r: var): void {
        const good = r.state === "ok" || r.state === "down";
        if (good)
            lastGood = Date.now();
        const base = good ? {
            uptime: -1,
            cpu: -1,
            mem: -1,
            disk: -1,
            load: -1,
            services: []
        } : result;
        result = Object.assign({}, base, r, {
            name: r.name || result.name,
            kind: src.kind,
            note: r.note ?? "",
            services: good ? r.services ?? [] : result.services,
            stale: !good && lastGood > 0
        });
    }

    LazyLoader {
        id: local

        active: root.src.kind === "local"

        ServerLocal {
            src: root.src
            onRead: r => root.take(r)
        }
    }

    onLiveChanged: if (!live && reader && typeof reader.abortAll === "function")
        reader.abortAll()
    // The kind's object may come after the timer's first tick: that read now
    onReaderChanged: if (reader && ticker.running)
        poll()

    LazyLoader {
        id: remote

        active: ["prometheus", "node", "glances", "kuma"].includes(root.src.kind)

        ServerRemote {
            src: root.src
            onRead: r => root.take(r)
        }
    }

    LazyLoader {
        id: command

        active: root.src.kind === "command"

        ServerCommand {
            src: root.src
            onRead: r => root.take(r)
        }
    }

    Timer {
        id: ticker

        interval: 1000 * (root.viewing ? root.src.interval : Math.max(root.background, root.src.interval))
        repeat: true
        triggeredOnStart: true
        running: root.live && (root.viewing || root.background > 0)
        onTriggered: root.poll()
    }
}
