import QtQuick
import Quickshell

import qs.registry

// A source of peeks that wait for their turn (a request open until it is
// answered, the notifications waiting): Peeks.pick() gives the turn to the
// source whose peek waiting ranks first. A source registers itself with
// Peeks while it exists; one that goes away takes its peek with it
// (Peeks.removeSource).
//
// A subtype sets `kinds`, `bestRank` and `holdsIsland`, and gives next() and
// an onEnded handler. Its kinds are PeekSpecs (registry/PeekKinds.qml): the
// spec's rank, fullscreen class and what a click opens. rankOf(), mayShow()
// and turn() read the spec and next(); a source whose peeks rank or show by
// rules of their own gives those instead.
Scope {
    id: root

    // The peek kinds it shows
    property list<string> kinds
    // The rank (Peeks.priorities) of its peek waiting to show; -1: none
    property int bestRank: -1
    // Something of it waits for the user: a pinned island doesn't close on
    // its own meanwhile (Island.qml)
    property bool holdsIsland: false

    // The peek to show now, while bestRank >= 0: { kind, data, duration,
    // first } as IslandState.peek() takes them
    function next(): var {
        return null;
    }

    // The rank (Peeks.priorities) of its peek of `kind` showing with `data`:
    // its PeekSpec's
    function rankOf(kind: string, data: var): int {
        return Peeks.specRank(kind);
    }

    // Its peek waiting may show now: the fullscreen rule for its PeekSpec's
    // class
    function mayShow(): bool {
        return Peeks.allowed(PeekKinds.byKind(next().kind)?.fullscreen ?? "");
    }

    // Its turn (Peeks.pick): its peek waiting shows at rest, or over a peek
    // ranked below it, but not while the pointer holds that one (a click
    // meant for it must not land on the new one: Peeks picks again when the
    // pointer leaves). Also called while a peek of its kinds shows and no
    // source's peek may show now (one held back by a fullscreen window still
    // waits: hence the bestRank check).
    function turn(): void {
        if (bestRank >= 0 && (IslandState.mode === "rest" || Peeks.shownPriority() > bestRank && !IslandState.peekHeld)) {
            const p = next();
            IslandState.peek(p.kind, p.data, p.duration, p.first);
        }
    }

    // A peek of its kinds ended (IslandState.peekEnded)
    signal ended(kind: string, data: var, reason: string, remaining: int)

    Connections {
        target: IslandState

        function onPeekEnded(kind: string, data: var, reason: string, remaining: int): void {
            if (root.kinds.includes(kind))
                root.ended(kind, data, reason, remaining);
        }
    }

    Component.onCompleted: Peeks.addSource(root)
    Component.onDestruction: Peeks.removeSource(root)
}
