pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

import qs.services
import qs.theme

// The idle dim (idle.dim): a DimWindow on every monitor while Idle.dimmed,
// and for the lift after it: the first input fades the shade out over
// idleLiftDuration before the windows go. Dimmed again during the lift, the
// shade turns back from where it is. On `mainOutput` the shade leaves out
// `hole` (the island while the countdown peeks).
Scope {
    id: root

    property string mainOutput: ""
    property rect hole: Qt.rect(0, 0, 0, 0)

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
            hole: modelData.name === root.mainOutput ? root.hole : Qt.rect(0, 0, 0, 0)
        }
    }
}
