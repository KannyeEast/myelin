pragma Singleton

import QtQuick
import Quickshell

import qs.services

// Gallery fixture for modules/sound/Audio.qml: the world's outputs and app
// streams (Fixture, in qs.services) as plain objects (no PipeWire); setters
// do nothing.
//
// world.audio: { volume, muted, ready, sink (index into sinks), sinks: [{
// name, description }], streams: [{ app, media, volume, muted }] }
Singleton {
    id: root

    readonly property var data: Fixture.world.audio ?? {}

    readonly property var sinks: (data.sinks ?? []).map(s => ({
                name: s.name ?? "",
                description: s.description ?? "",
                nickname: ""
            }))
    readonly property var sink: sinks[data.sink ?? 0] ?? null
    readonly property bool ready: (data.ready ?? true) && sink !== null
    readonly property real volume: ready ? data.volume ?? 0 : 0
    readonly property bool muted: ready ? data.muted ?? false : false

    readonly property var streams: (data.streams ?? []).map(s => ({
                app: s.app,
                media: s.media ?? "",
                volume: s.volume ?? 1,
                muted: s.muted ?? false
            }))
    readonly property var readyStreams: streams
    readonly property var apps: [...new Set(readyStreams.map(n => n.app))]

    property bool streamsWanted: false

    signal adjusted(volume: real, muted: bool)
    signal switched(name: string, headphones: bool)

    function setVolume(value: real): void {
    }

    function setMuted(value: bool): void {
    }

    function toggleMute(): void {
    }

    // Same as the real one
    function sinkName(node: var): string {
        return node.description || node.nickname || node.name;
    }

    function setDefaultSink(node: var): void {
    }

    function appStreams(app: string): var {
        return readyStreams.filter(n => n.app === app);
    }

    // Same rules as the real one: the title with one stream, else the count
    function appDetail(app: string): string {
        const streams = appStreams(app);
        if (streams.length > 1)
            return streams.length + " streams";
        return streams.length === 1 ? streams[0].media : "";
    }

    function appVolume(app: string): real {
        return appStreams(app).reduce((v, n) => Math.max(v, n.volume), 0);
    }

    function appMuted(app: string): bool {
        const streams = appStreams(app);
        return streams.length > 0 && streams.every(n => n.muted);
    }

    function setAppVolume(app: string, value: real): void {
    }

    function setAppMuted(app: string, value: bool): void {
    }
}
