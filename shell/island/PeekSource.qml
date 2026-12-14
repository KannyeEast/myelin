import QtQuick
import Quickshell

// A source of peeks that wait for their turn (a request open until it is
// answered): Peeks.pick() asks every source that exists for its best peek
// before the notifications. A source registers itself with Peeks while it
// exists; one that goes away takes its peek with it (Peeks.removeSource).
//
// A subtype sets `kinds`, `bestRank` and `holdsIsland`, and gives next() and
// an onEnded handler. Its kinds are PeekSpecs (registry/PeekKinds.qml): the
// spec's rank, fullscreen class and what a click opens.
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
