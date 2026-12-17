pragma Singleton

import QtQuick
import Quickshell

import qs.lib
import qs.registry
import qs.services
import qs.theme

// Which event peeks, and when: the one place for the peek rules. IslandState
// shows a peek; the peek sources (PeekSource, `sources`: the modules' queues
// and requests, the notifications module's NotificationSource among them)
// keep what they have waiting. Events come in through level() and status() (a key or a switch,
// of a kind whose PeekSpec has that shape) and pickLater() (what a source
// has waiting changed, the island is at rest again).
//
// One peek at a time. A level peek (a key pressed) shows at once, over any
// peek, and never waits: one that can't show now is dropped. A status peek
// (something switched) never waits either: it takes the place of a level
// or status peek or one ranked below it, and is dropped over a peek ranked
// above it. A source's peek waits behind a level peek and the peeks ranked
// above it, and goes before the peeks ranked below it (over a fullscreen
// window its kind's PeekSpec.fullscreen class decides): the source whose
// peek ranks first takes its turn (PeekSource.turn()).
Singleton {
    id: root

    // Lower goes first (a PeekSpec's rank names one). The design ranks a
    // critical notification (and a prompt) above a level key; a key the user
    // just pressed still shows over one (it comes back after). A prompt, a
    // request that waits for an answer, goes before a critical notification.
    readonly property var priorities: ({
            level: 0,
            prompt: 1,
            critical: 2,
            status: 3,
            normal: 4,
            low: 5
        })

    // The peek sources that exist (PeekSource registers itself); a new
    // list on every change, never changed in place
    property var sources: []
    // One of them waits for the user: a pinned island stays open
    readonly property bool holdsIsland: sources.some(s => s.holdsIsland)

    // What may peek while a fullscreen window covers the island's output, by
    // peek.fullscreen; the others wait (notifications, a source's peek) or are
    // dropped (level keys, status). A low notification never peeks over one;
    // a kind of the class "always" (PeekSpec.fullscreen) always does.
    readonly property var fullscreenKinds: ({
            quiet: ["level", "critical"],
            all: ["level", "critical", "normal", "status"],
            none: []
        })

    // The bar or a panel is open
    readonly property bool open: IslandState.rank(IslandState.mode) >= 2

    // A kind may peek now (the fullscreen rule): `kind` is a class of
    // fullscreenKinds, or "always"
    function allowed(kind: string): bool {
        return kind === "always" || !IslandState.fullscreenWindow || fullscreenKinds[Settings.peekFullscreen].includes(kind);
    }

    // A level key: `kind` a level kind of the registry (PeekKinds), `data`
    // what its PeekSpec.present reads. Shows for peek.hold.level. Refused
    // over an open state (IslandState.peek).
    function level(kind: string, data: var): void {
        checkIcon(kind, data);
        if (Settings.peek.level && allowed(PeekKinds.byKind(kind)?.fullscreen ?? ""))
            IslandState.peek(kind, data, Settings.peek.hold.level, -1);
    }

    // A level or status event whose look (its PeekSpec.present) names an
    // icon that is no name in theme/Icons.qml: PeekView shows none; warned
    // once per kind and name
    function checkIcon(kind: string, data: var): void {
        if (PeekKinds.byKind(kind) === null)
            return;
        const name = String(PeekKinds.look(kind, data).icon ?? "");
        if (typeof Icons[name] !== "string")
            Log.warnOnce("island", `peek icon ${kind} ${name}`, `the ${kind} peek's icon "${name}" is no name in theme/Icons.qml`);
    }

    // The priority of the peek showing (priorities), -1 at rest: what the
    // source of its kind says (PeekSource.rankOf), else its PeekSpec's rank
    function shownPriority(): int {
        if (IslandState.mode !== "peek")
            return -1;
        const kind = IslandState.peekKind;
        const owner = sources.find(s => s.kinds.includes(kind)) ?? null;
        return owner !== null ? owner.rankOf(kind, IslandState.peekData) : specRank(kind);
    }

    // The priority of `kind`'s PeekSpec rank
    function specRank(kind: string): int {
        return priorities[PeekKinds.byKind(kind)?.rank];
    }

    // A status change: `kind` a status kind of the registry (PeekKinds),
    // `data` what its PeekSpec.present reads. Shows now or never (see the
    // top), for peek.hold.status.
    function status(kind: string, data: var): void {
        statusFor(kind, data, Settings.peek.hold.status);
    }

    // The same, for `hold` ms (0: until it is ended or dismissed; the idle
    // countdown, which ends itself)
    function statusFor(kind: string, data: var, hold: int): void {
        checkIcon(kind, data);
        if (!Settings.peek.status || !allowed(PeekKinds.byKind(kind)?.fullscreen ?? ""))
            return;
        const shown = shownPriority();
        if (shown === priorities.level || shown === -1 || shown >= priorities.status)
            IslandState.peek(kind, data, hold, -1);
    }

    // A source came (its Component.onCompleted)
    function addSource(s: PeekSource): void {
        sources = sources.concat([s]);
    }

    // A source goes away (its Component.onDestruction): its peek showing
    // ends ("dismissed")
    function removeSource(s: PeekSource): void {
        sources = sources.filter(x => x !== s);
        if (IslandState.mode === "peek" && s.kinds.includes(IslandState.peekKind))
            IslandState.closeWith("dismissed");
    }

    // Gives the turn to the source whose peek waiting ranks first (the
    // lowest bestRank) and may show now (PeekSource.mayShow()), the first
    // registered of the same rank; it decides whether its peek shows (all
    // wait behind an open state). With none, a peek showing hears from its
    // source (a summary with nothing left to stand for ends).
    function pick(): void {
        const mode = IslandState.mode;
        if (mode !== "rest" && mode !== "peek")
            return;
        let winner = null;
        for (const s of sources) {
            if (s.bestRank >= 0 && (winner === null || s.bestRank < winner.bestRank) && s.mayShow())
                winner = s;
        }
        if (winner !== null) {
            winner.turn();
            return;
        }
        if (mode === "peek")
            sources.find(s => s.kinds.includes(IslandState.peekKind))?.turn();
    }

    // pick() once the events of this moment are in: what a source has
    // waiting changed, the island came back to rest
    function pickLater(): void {
        Qt.callLater(root.pick);
    }

    Connections {
        target: IslandState

        // The pointer left the peek: a source's peek held back meanwhile may
        // take its place now
        function onPeekHeldChanged(): void {
            if (!IslandState.peekHeld)
                root.pickLater();
        }
        function onModeChanged(): void {
            if (IslandState.mode === "rest")
                root.pickLater();
        }
        // A fullscreen window came or went: what it held back may peek
        function onFullscreenWindowChanged(): void {
            root.pickLater();
        }
    }
}
