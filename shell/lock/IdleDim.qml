import QtQuick
import Quickshell

import qs.services
import qs.theme

// The idle dim (idle.dim): a DimWindow on every monitor while Idle.dimmed,
// and for the lift after it: the first input fades the shade out over
// idleLiftDuration before the windows go. Dimmed again during the lift, the
// shade turns back from where it is.
Scope {
    id: root

    // The windows exist: while dimmed and until the lift has run
    property bool shown: Idle.dimmed

    Connections {
        target: Idle

        function onDimmedChanged(): void {
            if (Idle.dimmed) {
                lift.stop();
                root.shown = true;
            } else {
                lift.restart();
            }
        }
    }

    Timer {
        id: lift

        interval: Theme.idleLiftDuration
        onTriggered: root.shown = false
    }

    Variants {
        model: root.shown ? Quickshell.screens : []

        DimWindow {
            required property var modelData
            screen: modelData
            dimmed: Idle.dimmed
        }
    }
}
