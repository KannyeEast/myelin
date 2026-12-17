pragma Singleton

import QtQuick
import Quickshell

import qs.services

import "Sinks.js" as Sinks

// Gallery fixture for modules/sound/Audio.qml: the world's outputs, app
// streams and microphone (Fixture, in qs.services) as plain objects (no
// PipeWire, no BlueZ); setters do nothing. It gives Bus the microphone
// itself while the sound module is on (the gallery runs no Main.qml): the
// bar's mic glyph.
//
// world.audio: { volume, muted, ready, sink (index into sinks), sinks: [{
// name, description, properties (PipeWire's: Sinks.kind reads them),
// battery (0..1, a Bluetooth output's) }], streams: [{ app, icon (a
// picture's path), volume, muted, sink (index into sinks: the output it
// plays on) }], mic: { volume, muted, apps (the apps recording) },
// canMove (Play on works; default true) }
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
    readonly property real max: Sinks.highest(Settings)
    readonly property real step: Sinks.step(Settings)

    readonly property var streams: (data.streams ?? []).map(s => ({
                app: s.app,
                icon: s.icon ?? "",
                volume: s.volume ?? 1,
                muted: s.muted ?? false,
                sink: s.sink ?? data.sink ?? 0
            }))
    readonly property var readyStreams: streams
    readonly property var apps: [...new Set(readyStreams.map(n => n.app))]

    property bool viewing: false

    readonly property var mic: data.mic ?? null
    readonly property bool micReady: mic !== null
    readonly property real micVolume: mic?.volume ?? 0
    readonly property bool micMuted: mic?.muted ?? false
    readonly property var recordingApps: mic?.apps ?? []
    readonly property bool micShown: Sinks.micShown(Settings, recordingApps.length > 0)
    readonly property bool canMove: data.canMove ?? true

    signal adjusted(volume: real, muted: bool)
    signal switched(name: string, headphones: bool)

    function setVolume(value: real): bool {
        return false;
    }

    function stepVolume(steps: int): bool {
        return false;
    }

    function setMuted(value: bool): void {
    }

    function toggleMute(): void {
    }

    function setMicVolume(value: real): void {
    }

    function setMicMuted(value: bool): void {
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

    // The output of the app's first stream
    function appOutput(app: string): var {
        const s = appStreams(app)[0];
        return s ? sinks[s.sink] ?? null : null;
    }

    function playOn(app: string, node: var): void {
    }

    LazyLoader {
        active: Settings.moduleOn("sound")

        MicProvider {}
    }
}
