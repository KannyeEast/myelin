// The sound module's runtime, while it is on: the volume and output peeks,
// the `volume` IPC target of the volume keys, Bus's microphone provider
import QtQuick
import Quickshell
import Quickshell.Io

import qs.island

Scope {
    id: root

    // The microphone in use, for Bus (the bar's mic glyph)
    MicProvider {}

    function peekVolume(volume: real, muted: bool): void {
        Peeks.level("volume", {
            level: volume,
            muted: muted
        });
    }

    // A volume key that changes nothing (up at sound.max, down at 0) peeks
    // the volume as it is; a change peeks through Audio's `adjusted`
    function keyPressed(changed: bool): void {
        if (!changed && Audio.ready)
            peekVolume(Audio.volume, Audio.muted);
    }

    // Audio's events peek through Peeks (the rules: island/Peeks.qml): only
    // over the rest notch or a peek, so never while the sound state is open.
    Connections {
        target: Audio

        function onAdjusted(volume: real, muted: bool): void {
            root.peekVolume(volume, muted);
        }
        function onSwitched(name: string, headphones: bool): void {
            Peeks.status("output", {
                name: name,
                headphones: headphones
            });
        }
    }

    // myelin ipc call volume up
    // For the volume keys, on the default output: up and down step by
    // sound.step percent (as the sliders do, up to sound.max), set <percent>
    // sets it (0 to sound.max), mute toggles its mute.
    IpcHandler {
        target: "volume"

        function up(): void {
            root.keyPressed(Audio.stepVolume(1));
        }
        function down(): void {
            root.keyPressed(Audio.stepVolume(-1));
        }
        function set(percent: int): void {
            root.keyPressed(Audio.setVolume(percent / 100));
        }
        function mute(): void {
            Audio.toggleMute();
        }
    }
}
