pragma Singleton

import QtQuick
import Quickshell

import qs.generated

// The peek kinds declared as a PeekSpec: the core's (`core`) and each
// module's (ModuleSpec.peeks, through generated/Modules.qml). IslandState
// takes the wide kinds and what a click opens from them, Peeks a kind's rank
// and its fullscreen class, PeekView a wide kind's content. The level and
// status kinds and the notifications' are not declared here: IslandState and
// Peeks name them.
// Imports only QtQuick, Quickshell and the generated module list, like
// Views.qml: Settings imports this folder, also in the Nix build's settings
// check.
Singleton {
    id: root

    readonly property list<PeekSpec> core: [
        // A Bluetooth pairing request that can be answered with a click,
        // until it is answered; over any notification, in Do not disturb and
        // over a fullscreen window
        PeekSpec {
            kind: "pairing"
            shape: "wide"
            rank: "prompt"
            opens: "network"
            fullscreen: "always"
            content: Qt.resolvedUrl("../island/PairingPeek.qml")
        }
    ]

    // The core's kinds, then the modules' in folder order
    readonly property var all: Array.from(Modules.all).reduce((specs, m) => specs.concat(Array.from(m.peeks)), Array.from(core))

    // The spec of a kind, or null (the first one declared wins)
    function byKind(kind: string): PeekSpec {
        return all.find(p => p.kind === kind) ?? null;
    }
}
