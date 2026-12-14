pragma Singleton

import QtQuick
import Quickshell

import qs.generated

// The peek kinds declared as a PeekSpec: the core's (`core`) and each
// module's (ModuleSpec.peeks, through generated/Modules.qml). IslandState
// takes the level and wide kinds and what a click opens from them, Peeks a
// kind's rank and its fullscreen class, PeekView a level or status kind's
// look and a wide kind's content. The notifications' kinds are not declared
// here: IslandState and Peeks name them.
// Imports only QtQuick, Quickshell and the generated module list, like
// Views.qml: Settings imports this folder, also in the Nix build's settings
// check.
Singleton {
    id: root

    readonly property list<PeekSpec> core: [
        // A volume key: { level, muted }
        PeekSpec {
            kind: "volume"
            shape: "level"
            rank: "level"
            opens: "sound"
            fullscreen: "level"
            present: d => ({
                    icon: d.muted === true ? "volumeX" : "volume2",
                    value: d.level,
                    muted: d.muted === true
                })
        },
        // A brightness key: { level }
        PeekSpec {
            kind: "brightness"
            shape: "level"
            rank: "level"
            opens: "sound"
            fullscreen: "level"
            present: d => ({
                    icon: "sun",
                    value: d.level
                })
        },
        // A keyboard light key: { level }
        PeekSpec {
            kind: "keyboard"
            shape: "level"
            rank: "level"
            opens: "sound"
            fullscreen: "level"
            present: d => ({
                    icon: "keyboard",
                    value: d.level
                })
        },
        // The default output switched to another device: { name, headphones }
        PeekSpec {
            kind: "output"
            shape: "status"
            rank: "status"
            opens: "sound"
            fullscreen: "status"
            present: d => ({
                    icon: d.headphones ? "headphones" : "volume2",
                    text: d.name ?? "",
                    value: "now playing here"
                })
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

    // What a kind's PeekSpec.present makes of an event's data: { icon,
    // value, muted, text }; {} for a kind without one
    function look(kind: string, data: var): var {
        const spec = byKind(kind);
        const present = spec ? spec.present : null;
        return typeof present === "function" ? present(data ?? {}) : {};
    }
}
