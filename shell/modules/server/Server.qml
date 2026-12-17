pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

import qs.lib
import qs.services

import "ServerModel.js" as ServerModel

// The Server panel's state: one ServerSource per entry of server.sources,
// their results merged into servers by name (ServerModel.merge): [{ name,
// state, note, uptime, cpu, mem, disk, load, services, stale }]. The
// sources are made again only when server.sources itself changes. Nothing
// runs while the module is off (`live`).
Singleton {
    id: root

    readonly property bool live: Settings.moduleOn("server")
    // The panel shows (ServerView binds it)
    property bool viewing: false
    readonly property int background: Settings.valueAt("server.background") ?? 60
    readonly property var metrics: Settings.valueAt("server.metrics") ?? []
    readonly property string sourcesKey: JSON.stringify(Settings.valueAt("server.sources") ?? [])
    readonly property var sources: ServerModel.normalize(JSON.parse(sourcesKey))

    // The sources made (a binding over objectAt() misses later ones)
    property var made: []
    readonly property var servers: ServerModel.merge(made.slice().sort((a, b) => a.src.id - b.src.id).map(s => s.result))
    readonly property bool anyDown: ServerModel.anyDown(servers)

    // A server's line under its name
    function summary(s: var): string {
        return ServerModel.summary(s, metrics, Format.uptimeText);
    }

    function refresh(): void {
        for (const s of made)
            s.poll();
    }

    onViewingChanged: if (viewing)
        refresh()

    Instantiator {
        model: root.sources

        delegate: ServerSource {
            required property var modelData

            src: modelData
            live: root.live
            viewing: root.viewing
            background: root.background
        }

        onObjectAdded: (index, object) => root.made = root.made.concat([object])
        onObjectRemoved: (index, object) => root.made = root.made.filter(o => o !== object)
    }
}
