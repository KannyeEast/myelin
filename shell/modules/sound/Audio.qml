pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire

import qs.lib
import qs.services

import "Sinks.js" as Sinks

// Volume of the default output (sink), the outputs to pick from, the apps
// playing audio (and moving one to another output), the apps recording from
// a microphone with the default input's volume, and the default output
// switching to another device, over PipeWire. A Bluetooth output's battery
// comes from BlueZ (Quickshell's Bluetooth), an app's icon from its stream
// or its desktop entry.
Singleton {
    id: root

    readonly property PwNode sink: Pipewire.defaultAudioSink
    // A node's audio properties stay empty until it is tracked (bound)
    readonly property bool ready: sink !== null && sink.ready && sink.audio !== null
    // 0..1, above 1 when boosted (up to `max`, or further by another
    // mixer); 0 without a sink
    readonly property real volume: ready ? sink.audio.volume : 0
    // The highest volume set here (Sinks.highest)
    readonly property real max: Sinks.highest(Settings)
    // A slider's step and a volume key's (Sinks.step)
    readonly property real step: Sinks.step(Settings)
    readonly property bool muted: ready ? sink.audio.muted : false

    // qmllint disable missing-property
    readonly property var nodes: Pipewire.nodes.values
    // qmllint enable missing-property
    // Outputs (hardware or virtual sinks, media class Audio/Sink or
    // Audio/Duplex); `sink` is the one in use. Their names need no binding,
    // their properties (Sinks.kind) do; see viewing.
    readonly property var sinks: nodes.filter(n => n.isSink && !n.isStream && n.audio !== null)
    // Apps playing audio (media class Stream/Output/Audio). Their volume and
    // properties are only real once bound; see viewing.
    readonly property var streams: nodes.filter(n => n.isSink && n.isStream && n.audio !== null)
    // The streams that are bound, so their names and levels can be shown
    readonly property var readyStreams: streams.filter(n => n.ready)
    // qmllint disable missing-property
    readonly property var links: Pipewire.linkGroups.values
    // qmllint enable missing-property
    // One entry per app (owner: a browser's tabs are one row, not one each),
    // by appName(); the functions below take such a name
    readonly property var apps: [...new Set(readyStreams.map(n => appName(n)))]
    // Set while a view shows the outputs and the streams; only then are they
    // bound, so they cost nothing while the sound view is closed
    property bool viewing: false

    // The default input (a microphone); its volume and mute are real while
    // it is bound: while `viewing` and micShown
    readonly property PwNode source: Pipewire.defaultAudioSource
    readonly property bool micReady: source !== null && source.ready && source.audio !== null
    readonly property real micVolume: micReady ? source.audio.volume : 0
    readonly property bool micMuted: micReady ? source.audio.muted : false
    // The links from an audio source (a microphone, Audio/Source) into a
    // capture stream (media class Stream/Input/Audio), bound always (a
    // link's state is real only then). A reader of an output's monitor (the
    // bar's synth: cava) reads from a sink, so it isn't among them.
    readonly property var micLinks: links.filter(l => l.source && l.target && isMic(l.source) && l.target.isStream)
    // The streams of those links that carry sound (Active: not paused, not
    // a filter idling on the mic), bound always too, for their properties
    readonly property var capturing: [...new Set(micLinks.filter(l => l.state === PwLinkState.Active).map(l => l.target))]
    // Apps recording: the capturing streams but level meters (isMeter)
    readonly property var recorders: capturing.filter(n => !isMeter(n))
    readonly property var recordingApps: [...new Set(recorders.filter(n => n.ready).map(n => appName(n)))]
    // The microphone shows (Sinks.micShown)
    readonly property bool micShown: Sinks.micShown(Settings, recorders.length > 0)

    // "Play on" can move an app to another output: pw-metadata is there and
    // there is more than one output
    readonly property bool canMove: Tools.available("pw-metadata") && sinks.length > 1
    // The desktop entries, for the apps' icons (read so an icon looked up
    // before the first scan finished is looked up again)
    // qmllint disable missing-property
    readonly property var entries: DesktopEntries.applications.values
    // qmllint enable missing-property

    // Volume or mute of the same sink changed (keys, another mixer, the
    // slider). Not sent for the first value of a sink: at startup, after a
    // default-sink switch (a headset connecting) or a PipeWire restart.
    signal adjusted(volume: real, muted: bool)

    // The last value seen while ready, { sink, volume, muted }; null while not
    // ready, so the first value after that is taken without a signal
    property var last: null

    // The default output became another one: its name, and whether it is
    // headphones or a headset. Sent once the new sink stayed the default for
    // `settleTime` ms, and only while the one before is still there: not at
    // startup, not after a PipeWire restart (Quickshell drops every node),
    // not when the output before went away (a headset turned off, or a
    // Bluetooth headset switching profiles: its sink is a new node, and the
    // default may pass another sink meanwhile, which the settle time
    // hides), not for an output picked here (setDefaultSink).
    signal switched(name: string, headphones: bool)

    // The default output that stayed (a node), null for none
    property var settled: null
    // The output setDefaultSink() asked for, until the next settled one
    property var picked: null
    readonly property int settleTime: 500

    // Reads the sink itself, not the properties above: on a sink switch their
    // bindings may still hold the old sink's values when this runs
    function track(): void {
        const audio = sink !== null && sink.ready ? sink.audio : null;
        if (audio === null) {
            last = null;
            return;
        }
        const previous = last;
        last = {
            sink: sink,
            volume: audio.volume,
            muted: audio.muted
        };
        if (previous && previous.sink === last.sink && (previous.volume !== last.volume || previous.muted !== last.muted))
            adjusted(last.volume, last.muted);
    }

    onReadyChanged: {
        track();
        settleTimer.restart();
    }
    onSinkChanged: {
        track();
        settleTimer.restart();
    }
    onVolumeChanged: track()
    onMutedChanged: track()

    // The sink stayed the default for settleTime: see switched. A sink not
    // bound yet waits for onReadyChanged.
    function settle(): void {
        if (sink !== null && !ready)
            return;
        const before = settled;
        settled = sink;
        if (sink === null)
            return;
        const mine = sink === picked;
        picked = null;
        if (before !== null && before !== sink && nodes.includes(before) && !mine)
            switched(Sinks.name(sink), Sinks.kind(sink) === "headphones");
    }

    Timer {
        id: settleTimer

        interval: root.settleTime
        onTriggered: root.settle()
    }

    // Within 0..max; false when there is no output or the volume is that
    // already
    function setVolume(value: real): bool {
        const v = Math.max(0, Math.min(max, value));
        if (!ready || Math.abs(v - volume) < 0.0005)
            return false;
        sink.audio.volume = v;
        return true;
    }

    // `steps` times `step` up (or down), as the sliders move (Steps.by);
    // false when the volume doesn't change
    function stepVolume(steps: int): bool {
        const v = Steps.by(volume, steps, step, max);
        return v >= 0 && setVolume(v);
    }

    function setMuted(value: bool): void {
        if (ready)
            sink.audio.muted = value;
    }

    function toggleMute(): void {
        setMuted(!muted);
    }

    // An audio source: a microphone (Audio/Source), not an output, not a
    // stream
    function isMic(node: var): bool {
        return !node.isSink && !node.isStream && node.audio !== null;
    }

    // A stream that only measures a level (a mixer's peak meter: PipeWire's
    // stream.monitor, or media.category Monitor or Manager); known once bound
    function isMeter(node: var): bool {
        const p = node.properties ?? {};
        return String(p["stream.monitor"]) === "true" || ["Monitor", "Manager"].includes(p["media.category"]);
    }

    // The default input's volume, within 0..1
    function setMicVolume(value: real): void {
        if (micReady)
            source.audio.volume = Math.max(0, Math.min(1, value));
    }

    function setMicMuted(value: bool): void {
        if (micReady)
            source.audio.muted = value;
    }

    // A Bluetooth output's battery (0..1), -1 when it isn't one or its
    // device doesn't report one: the BlueZ device with the sink's address
    // (BlueZ is asked only for a Bluetooth output)
    function sinkBattery(node: var): real {
        const address = (node?.properties?.["api.bluez5.address"] ?? "").toUpperCase();
        if (address === "")
            return -1;
        // qmllint disable missing-property
        const device = Bluetooth.devices.values.find(d => d.address.toUpperCase() === address);
        // qmllint enable missing-property
        return device && device.batteryAvailable ? device.battery : -1;
    }

    // Makes an output the default, as `wpctl set-default` does: WirePlumber
    // moves the streams over and remembers the choice. `sink` follows once
    // WirePlumber has switched; track() takes the new sink's first value
    // without a signal, so no peek, and no `switched` either.
    function setDefaultSink(node: var): void {
        if (node && sinks.includes(node)) {
            picked = node;
            Pipewire.preferredDefaultAudioSink = node;
        }
    }

    // An app's name: what it calls itself, else the node's own names
    function appName(node: var): string {
        const props = node.ready ? node.properties : {};
        return props["application.name"] || node.description || node.name;
    }

    function appStreams(app: string): var {
        return readyStreams.filter(n => appName(n) === app);
    }

    // The app's icon as an image source, "" for none: the icon its stream
    // names, else the icon of its desktop entry (by the app's id, its
    // program or its name)
    function appIcon(app: string): string {
        for (const n of appStreams(app)) {
            const p = n.properties;
            const named = p["application.icon-name"] || p["application.icon_name"];
            const source = named ? iconSource(named) : "";
            if (source !== "")
                return source;
        }
        if (entries.length === 0)
            return "";
        for (const n of appStreams(app)) {
            const p = n.properties;
            for (const id of [p["application.id"], p["pipewire.access.portal.app_id"], p["application.process.binary"], app]) {
                const entry = id ? DesktopEntries.heuristicLookup(id) : null;
                if (entry && entry.icon)
                    return iconSource(entry.icon);
            }
        }
        return "";
    }

    // A themed icon's name (or a file's path) as an image source, "" when
    // the theme has no such icon
    function iconSource(icon: string): string {
        return icon.startsWith("/") ? "file://" + icon : Quickshell.iconPath(icon, true);
    }

    // The loudest of the app's streams
    function appVolume(app: string): real {
        return appStreams(app).reduce((v, n) => Math.max(v, n.audio.volume), 0);
    }

    // Muted when every stream of the app is
    function appMuted(app: string): bool {
        const streams = appStreams(app);
        return streams.length > 0 && streams.every(n => n.audio.muted);
    }

    // Sets every stream of the app to the same level, within 0..max
    function setAppVolume(app: string, value: real): void {
        const v = Math.max(0, Math.min(max, value));
        for (const n of appStreams(app))
            n.audio.volume = v;
    }

    function setAppMuted(app: string, value: bool): void {
        for (const n of appStreams(app))
            n.audio.muted = value;
    }

    // The output the app plays on: the one its first linked stream links
    // to; null while none is linked
    function appOutput(app: string): var {
        for (const n of appStreams(app)) {
            const link = links.find(l => l.source === n && sinks.includes(l.target));
            if (link)
                return link.target;
        }
        return null;
    }

    // Moves the app's streams to an output, as `pw-metadata <stream id>
    // target.object <output's object.serial>` does: WirePlumber links them
    // there and remembers it for the app (it stores a target only when the
    // value is a serial; a node.name moves the stream but forgets it, the
    // fallback while the output's properties aren't bound). The default
    // output deletes that key instead, so they follow the default again. A
    // stream that doesn't move (node.dont-move) stays; an output gone
    // meanwhile: WirePlumber uses the default.
    function playOn(app: string, node: var): void {
        if (!canMove || !sinks.includes(node))
            return;
        const serial = node.properties?.["object.serial"];
        const target = serial !== undefined && serial !== "" ? String(serial) : node.name;
        for (const n of appStreams(app))
            Quickshell.execDetached(node === sink ? ["pw-metadata", "-d", String(n.id), "target.object"] : ["pw-metadata", String(n.id), "target.object", target]);
    }

    // Binds the default sink, the microphone's links and their capturing
    // streams; the tracker further down binds the other outputs and the
    // apps' streams while `viewing` is set, and the default input while the
    // microphone is shown too.
    PwObjectTracker {
        objects: (root.sink ? [root.sink] : []).concat(root.micLinks, root.capturing)
    }

    PwObjectTracker {
        objects: root.viewing ? root.sinks.concat(root.streams, root.micShown ? [root.source] : []) : []
    }
}
