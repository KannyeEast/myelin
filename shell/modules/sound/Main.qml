// The sound module's runtime, while it is on: the volume and output peeks
import QtQuick
import Quickshell

import qs.island

Scope {
    // Audio's events peek through Peeks (the rules: island/Peeks.qml): only
    // over the rest notch or a peek, so never while the sound state is open.
    Connections {
        target: Audio

        function onAdjusted(volume: real, muted: bool): void {
            Peeks.level("volume", {
                level: volume,
                muted: muted
            });
        }
        function onSwitched(name: string, headphones: bool): void {
            Peeks.status("output", {
                name: name,
                headphones: headphones
            });
        }
    }
}
