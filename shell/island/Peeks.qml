pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Notifications

import qs.lib
import qs.registry
import qs.services
import qs.theme

// Which event peeks, and when: the one place for the peek rules. IslandState
// shows a peek; Notifications keeps the queue of notifications waiting to
// peek (with Do not disturb, muted apps and stack tags); the peek sources
// (PeekSource, `sources`) keep what they have waiting. Events come in
// through level() and status() (a key or a switch, of a kind whose
// PeekSpec has that shape) and pick() (the queue changed, the island is at
// rest again).
//
// One peek at a time. A level peek (a key pressed) shows at once, over any
// peek, and never waits: one that can't show now is dropped. A status peek
// (something switched) never waits either: it takes the place of a level
// or status peek or a notification, and is dropped over a source's peek
// ranked above it or a critical notification. A source's peek waits only
// behind a level peek and the peeks ranked above it: it goes before the
// notifications ranked below it and takes the place of a peek ranked below
// it (Do not disturb doesn't hold it back; over a fullscreen window its
// kind's PeekSpec.fullscreen class decides). Notifications wait in the
// queue and peek by priority, then in order; a higher one pushes the one
// showing aside, which goes back to the queue with the time it had left (a
// source's peek pushed aside comes back while it waits).
//
// More non-critical notifications waiting than peek.collapse collapse into
// one summary peek (decided when the next peek is picked: until then the one
// showing counts them as +n). It leaves them in the queue and counts them
// live; when it times out, is dismissed or clicked they leave the queue
// (they stay in the history); one pushed aside comes back with the time it
// had left. Critical ones never collapse, nor with notifications.popups
// "replace".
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

    // The notifications a summary peek stands for: the non-critical ones
    // waiting that may peek now (not low ones over a fullscreen window)
    readonly property list<NotificationEntry> collapsible: Notifications.queue.filter(e => !e.critical && allowed(kindOf(e)))
    // ... and the newest of them (null without any)
    readonly property NotificationEntry newest: collapsible.reduce((a, e) => a === null || e.time > a.time ? e : a, null)
    // ms the summary had left when it was pushed aside; -1: none. Gone once
    // too few are left to collapse: the next summary is a new one.
    property int summaryLeft: -1

    onCollapsibleChanged: if (collapsible.length <= Settings.peek.collapse)
        summaryLeft = -1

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
    // Non-critical notifications go to the history without a peek:
    // peek.notifications is off, or something is open under peek.whileOpen
    // "history" (shell.qml binds Notifications.routeToHistory to it)
    readonly property bool routeToHistory: !Settings.peek.notifications || Settings.peek.whileOpen === "history" && open

    // A notification's kind: critical, normal or low
    function kindOf(e: NotificationEntry): string {
        return e.critical ? "critical" : e.urgency === NotificationUrgency.Low ? "low" : "normal";
    }

    // A kind may peek now (the fullscreen rule): `kind` is a class of
    // fullscreenKinds, or "always"
    function allowed(kind: string): bool {
        return kind === "always" || !IslandState.fullscreenWindow || fullscreenKinds[Settings.peekFullscreen].includes(kind);
    }

    // A level key: `kind` a level kind of the registry (PeekKinds), `data`
    // what its PeekSpec.present reads. Shows for peek.hold.level (or an old
    // key of its kind that is still set: Settings.peekDurations). Refused
    // over an open state (IslandState.peek).
    function level(kind: string, data: var): void {
        checkIcon(kind, data);
        if (Settings.peek.level && allowed(PeekKinds.byKind(kind)?.fullscreen ?? ""))
            IslandState.peek(kind, data, Settings.peekDurations[kind] ?? Settings.peek.hold.level, -1);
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

    // The priority of the peek showing (priorities), -1 at rest
    function shownPriority(): int {
        if (IslandState.mode !== "peek")
            return -1;
        const kind = IslandState.peekKind;
        if (kind === "notification")
            return priorities[IslandState.peekData.entry ? kindOf(IslandState.peekData.entry) : "normal"];
        return priorities[kind === "summary" ? "normal" : PeekKinds.byKind(kind)?.rank];
    }

    // A status change: `kind` a status kind of the registry (PeekKinds),
    // `data` what its PeekSpec.present reads. Shows now or never (see the
    // top).
    function status(kind: string, data: var): void {
        checkIcon(kind, data);
        if (!Settings.peek.status || !allowed(PeekKinds.byKind(kind)?.fullscreen ?? ""))
            return;
        const shown = shownPriority();
        if (shown === priorities.level || shown === -1 || shown >= priorities.status)
            IslandState.peek(kind, data, Settings.peek.hold.status, -1);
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

    // The source whose peek goes next, or null: the lowest bestRank below
    // `limit` (the best waiting notification's rank) whose peek may show now
    // (the fullscreen rule); the first registered of the same rank
    function source(limit: int): PeekSource {
        let pick = null;
        for (const s of sources) {
            if (s.bestRank >= 0 && s.bestRank < (pick === null ? limit : pick.bestRank) && allowed(PeekKinds.byKind(s.next().kind)?.fullscreen ?? ""))
                pick = s;
        }
        return pick;
    }

    // The waiting notification to peek next, or null: the first of the
    // highest priority among those that may peek now
    function best(): NotificationEntry {
        let pick = null;
        for (const e of Notifications.queue) {
            if (allowed(kindOf(e)) && (pick === null || priorities[kindOf(e)] < priorities[kindOf(pick)]))
                pick = e;
        }
        return pick;
    }

    // Peeks the source's peek waiting (source()), else the best waiting
    // notification when it may: over the rest notch (or the summary, when it
    // collapses), or over a notification peek of a lower priority (that one
    // goes back to the queue) or one notifications.popups "replace" lets it
    // replace (that one is done); a critical one over the summary. The
    // source's peek goes over any peek ranked below it, but not while the
    // pointer holds that one (a click meant for it must not land on the new
    // one: shell.qml picks again when the pointer leaves); both wait behind a
    // level peek and an open state, notifications also behind a source's
    // peek. A summary with nothing left to stand for ends.
    function pick(): void {
        const mode = IslandState.mode;
        if (mode !== "rest" && mode !== "peek")
            return;
        const e = best();
        const s = source(e === null ? priorities.low + 1 : priorities[kindOf(e)]);
        if (s !== null) {
            if (mode === "rest" || shownPriority() > s.bestRank && !IslandState.peekHeld) {
                const p = s.next();
                IslandState.peek(p.kind, p.data, p.duration, p.first);
            }
            return;
        }
        const summary = mode === "peek" && IslandState.peekKind === "summary";
        if (summary && collapsible.length === 0) {
            IslandState.closeWith("dismissed");
            return;
        }
        if (e === null)
            return;
        if (mode === "rest") {
            if (collapses(e))
                showSummary();
            else
                show(e);
            return;
        }
        if (summary) {
            if (e.critical)
                show(e);
            return;
        }
        const shown = Notifications.showing;
        if (IslandState.peekKind !== "notification" || shown === null)
            return;
        if (Notifications.preempts(e)) {
            // take() finishes the one showing, so its peekEnded finds
            // nothing to put back
            const first = e.remaining;
            Notifications.take(e);
            IslandState.peek("notification", {
                entry: e
            }, Notifications.peekDuration(e), first > 0 ? first : -1);
        } else if (priorities[kindOf(e)] < priorities[kindOf(shown)]) {
            show(e);
        }
    }

    // The best waiting one, `e`, would show: the queue collapses into the
    // summary instead (peek.collapse 0: never)
    function collapses(e: NotificationEntry): bool {
        const max = Settings.peek.collapse;
        return !e.critical && max > 0 && collapsible.length > max && Notifications.config.popups !== "replace";
    }

    // The summary peek, for as long as its newest notification would peek
    // (or what it had left when it was pushed aside)
    function showSummary(): void {
        IslandState.peek("summary", {}, Notifications.peekDuration(newest), summaryLeft);
        summaryLeft = -1;
    }

    // How the summary peek ended (IslandState.peekEnded): pushed aside (or
    // under an opened state with peek.whileOpen "after") it keeps its
    // notifications waiting and the time it had left; else (timeout,
    // dismissed, clicked) they leave the queue and stay in the history.
    // Opened under "history", the queue goes to the history anyway.
    function summaryDone(reason: string, remaining: int): void {
        if (reason === "replaced" || reason === "opened" && Settings.peek.whileOpen === "after") {
            summaryLeft = remaining > 0 ? remaining : -1;
            return;
        }
        summaryLeft = -1;
        Notifications.unqueue(collapsible);
    }

    // Peeks `e` (first for what it had left when it was pushed aside): the
    // peek showing ends first ("replaced": a notification goes back to the
    // queue), then `e` leaves the queue
    function show(e: NotificationEntry): void {
        IslandState.peek("notification", {
            entry: e
        }, Notifications.peekDuration(e), e.remaining > 0 ? e.remaining : -1);
        if (IslandState.mode === "peek" && IslandState.peekData.entry === e)
            Notifications.take(e);
    }

    // The fullscreen window is gone: a non-critical notification that waited
    // longer than peek.fullscreenWait stays in the history only
    function leftFullscreen(): void {
        const wait = Settings.peek.fullscreenWait * 1000;
        const now = Date.now();
        Notifications.unqueue(Notifications.queue.filter(e => !e.critical && (wait === 0 || now - e.time > wait)));
    }
}
