pragma Singleton

import QtQuick
import Quickshell

import qs.generated

// The peek kinds declared as a PeekSpec: the core's (`core`) and each
// module's (ModuleSpec.peeks, through generated/Modules.qml). IslandState
// takes the level and wide kinds and what a click opens from them, Peeks and
// the peek sources a kind's rank and its fullscreen class, PeekView a level or status kind's
// look and a wide kind's content.
// Imports only QtQuick, Quickshell and the generated module list, like
// Views.qml: Settings imports this folder, also in the Nix build's settings
// check.
Singleton {
    id: root

    readonly property list<PeekSpec> core: [
        // A notification: { entry } (a NotificationEntry). Its source
        // (island/NotificationSource.qml) ranks it and takes its fullscreen
        // class by its own kind (critical, normal, low:
        // NotificationPeeks.kindOf); the rank here is one's whose
        // notification is gone.
        PeekSpec {
            kind: "notification"
            shape: "wide"
            rank: "normal"
            opens: "notifications"
            content: Qt.resolvedUrl("../island/NotificationPeek.qml")
        },
        // The notifications waiting, collapsed into one
        // (NotificationSource): {}. Over a fullscreen window it follows the
        // notifications it stands for.
        PeekSpec {
            kind: "summary"
            shape: "wide"
            rank: "normal"
            opens: "notifications"
            content: Qt.resolvedUrl("../island/SummaryPeek.qml")
        },
        // The keyboard layout switched: { name }
        PeekSpec {
            kind: "layout"
            shape: "status"
            rank: "status"
            opens: ""
            fullscreen: "status"
            present: d => ({
                    icon: "languages",
                    text: "Keyboard layout",
                    value: d.name ?? ""
                })
        }
    ]

    // The core's kinds, then the modules' in folder order
    readonly property var all: Array.from(Modules.all).reduce((specs, m) => specs.concat(Array.from(m.peeks)), Array.from(core))

    // The spec of a kind, or null (the first one declared wins)
    function byKind(kind: string): PeekSpec {
        return all.find(p => p.kind === kind) ?? null;
    }

    // What a kind's PeekSpec.present makes of an event's data (its look, see
    // there); {} for a kind without one
    function look(kind: string, data: var): var {
        const spec = byKind(kind);
        const present = spec ? spec.present : null;
        return typeof present === "function" ? present(data ?? {}) : {};
    }
}
