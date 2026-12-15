import QtQuick

import qs.island
import qs.registry

import "PairKinds.js" as PairKinds

// The open Bluetooth pairing request (Bluez) as a peek source (Main.qml
// makes one while the module and bluetooth.enable are on). A request that can be answered with a
// click peeks (PairingPeek) until it is answered, a code shown for typing at
// most `cap` ms; a code to type here, or any request while the bar or a
// panel is open, opens the network view instead.
PeekSource {
    id: root

    // The pairing peek's kind (Module.qml)
    readonly property PeekSpec spec: PeekKinds.byKind("pairing")
    // ms the peek of a code shown for typing stays at most: nothing to answer
    // there, and BlueZ never ends such a request by itself
    readonly property int cap: 60000
    // The peek of the open request ended for good (its time ran out, or it
    // was dismissed): it doesn't come back for this request (the network
    // view still shows it)
    property bool done: false
    // The request peeks: open, answerable on the peek, not done
    readonly property bool waiting: Bluez.requestKind !== "" && !PairKinds.entry.includes(Bluez.requestKind) && !done

    kinds: [spec.kind]
    bestRank: waiting ? Peeks.priorities[spec.rank] : -1
    // Any open request, also one answered in the network view
    holdsIsland: Bluez.requestKind !== ""

    function next(): var {
        return {
            kind: spec.kind,
            data: {},
            duration: PairKinds.display.includes(Bluez.requestKind) ? cap : 0,
            first: -1
        };
    }

    // Its time ran out or it was dismissed: not again for this request;
    // else (pushed aside, the island opened over it, a click opened the
    // network view) it comes back once the island is at rest, while the
    // request is open
    onEnded: (kind, data, reason, remaining) => {
        if (reason === "timeout" || reason === "dismissed")
            done = true;
    }

    // The request changed: one that can be answered on the peek peeks
    // (Peeks.pickLater); with the bar or a panel open the network view opens on
    // it, as it does for a code to type; one that ended takes its peek with
    // it
    Connections {
        target: Bluez

        function onRequestKindChanged(): void {
            root.done = false;
            const kind = Bluez.requestKind;
            if (kind === "") {
                if (IslandState.mode === "peek" && root.kinds.includes(IslandState.peekKind))
                    IslandState.closeWith("dismissed");
            } else if (!PairKinds.entry.includes(kind) && !Peeks.open) {
                Peeks.pickLater();
            } else {
                IslandState.open(root.spec.opens, false);
            }
        }
    }
}
