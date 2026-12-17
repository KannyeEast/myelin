import QtQuick
import Quickshell

import qs.services

// While the idle dim is up (Idle.dimmed), the seconds to the lock as a
// status peek ("idle"), updated in place every second; it ends when the dim
// lifts, not after peek.hold.status. `hole` is the island's hit area while
// that peek shows, for the dim to leave out (IdleDim), so the peek stays
// readable over it.
Scope {
    id: root

    readonly property bool showing: IslandState.mode === "peek" && IslandState.peekKind === "idle"
    readonly property rect hole: showing ? IslandState.hitRect : Qt.rect(0, 0, 0, 0)

    function seconds(): int {
        return Math.max(0, Math.ceil((Idle.lockAt - Date.now()) / 1000));
    }

    Timer {
        interval: 1000
        repeat: true
        triggeredOnStart: true
        running: Idle.dimmed && Idle.lockAt > 0
        onTriggered: {
            const data = {
                seconds: root.seconds()
            };
            // Without a time of its own: with peek.hold.status under a
            // second it would end between two ticks and peek anew each time
            if (root.showing)
                IslandState.updatePeek("idle", data);
            else
                Peeks.statusFor("idle", data, 0);
        }
    }

    Connections {
        target: Idle

        function onDimmedChanged(): void {
            if (!Idle.dimmed && root.showing)
                IslandState.closeWith("dismissed");
        }
    }
}
