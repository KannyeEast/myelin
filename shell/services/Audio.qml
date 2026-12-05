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

    function setVolume(value: real): void {
        if (ready)
            sink.audio.volume = Math.max(0, Math.min(1, value));
    }

    PwObjectTracker {
        objects: root.sink ? [root.sink] : []
    }
}
