pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

// Volume of the default output (sink), over PipeWire.
Singleton {
    id: root

    readonly property PwNode sink: Pipewire.defaultAudioSink
    // A node's audio properties stay empty until it is tracked (bound)
    readonly property bool ready: sink !== null && sink.ready && sink.audio !== null
    // 0..1, or above 1 when something else boosted it; 0 without a sink
    readonly property real volume: ready ? sink.audio.volume : 0
    readonly property bool muted: ready ? sink.audio.muted : false

    // Volume or mute of the same sink changed (keys, another mixer, the
    // slider). Not sent for the first value of a sink: at startup, after a
    // default-sink switch (a headset connecting) or a PipeWire restart.
    signal adjusted(volume: real, muted: bool)

    // The last value seen while ready, { sink, volume, muted }; null while not
    // ready, so the first value after that is taken without a signal
    property var last: null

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

    onReadyChanged: track()
    onSinkChanged: track()
    onVolumeChanged: track()
    onMutedChanged: track()

    function setVolume(value: real): void {
        if (ready)
            sink.audio.volume = Math.max(0, Math.min(1, value));
    }

    PwObjectTracker {
        objects: root.sink ? [root.sink] : []
    }
}
