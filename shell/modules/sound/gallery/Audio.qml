pragma Singleton

import QtQuick
import Quickshell

import qs.services

// Gallery fixture for modules/sound/Audio.qml: the world's outputs and app
// streams (Fixture, in qs.services) as plain objects (no PipeWire, no
// BlueZ); setters do nothing.
//
// world.audio: { volume, muted, ready, sink (index into sinks), sinks: [{
// name, description, properties (PipeWire's: Sinks.kind reads them),
// battery (0..1, a Bluetooth output's) }], streams: [{ app, icon (a
// picture's path), volume, muted }] }
Singleton {
    id: root

    readonly property var data: Fixture.world.audio ?? {}

    readonly property var sinks: (data.sinks ?? []).map(s => ({
                name: s.name ?? "",
                description: s.description ?? "",
                nickname: "",
                properties: s.properties ?? {},
                battery: s.battery ?? -1
            }))
    readonly property var sink: sinks[data.sink ?? 0] ?? null
    readonly property bool ready: (data.ready ?? true) && sink !== null
    readonly property real volume: ready ? data.volume ?? 0 : 0
    readonly property bool muted: ready ? data.muted ?? false : false
    // Same as the real one
    readonly property real max: Settings.valueAt("sound.max") / 100

    readonly property var streams: (data.streams ?? []).map(s => ({
                app: s.app,
                icon: s.icon ?? "",
                volume: s.volume ?? 1,
                muted: s.muted ?? false
            }))
    readonly property var readyStreams: streams
    readonly property var apps: [...new Set(readyStreams.map(n => n.app))]

    property bool viewing: false

    signal adjusted(volume: real, muted: bool)
    signal switched(name: string, headphones: bool)

    function setVolume(value: real): void {
    }

    function setMuted(value: bool): void {
    }

    function toggleMute(): void {
    }

    function sinkBattery(node: var): real {
        return node?.battery ?? -1;
    }

    function setDefaultSink(node: var): void {
    }

    function appStreams(app: string): var {
        return readyStreams.filter(n => n.app === app);
    }

    // The first picture among the app's streams
    function appIcon(app: string): string {
        const s = appStreams(app).find(n => n.icon !== "");
        return s ? "file://" + s.icon : "";
    }

    // Same rules as the real ones: the loudest stream; muted when all are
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
