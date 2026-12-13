pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Notifications

import qs.services

// Which event peeks, and when: the one place for the peek rules. IslandState
// shows a peek; Notifications keeps the queue of notifications waiting to
// peek (with Do not disturb, muted apps and stack tags); shell.qml feeds the
// events in (level keys, the queue changing, the island at rest again).
//
// One peek at a time. A level key (volume, brightness, the keyboard light)
// shows at once, over any peek, and never waits: one that can't show now is
// dropped. Notifications wait in the queue and peek by priority, then in
// order; a higher one pushes the one showing aside, which goes back to the
// queue with the time it had left.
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

    // Lower goes first. The design ranks a critical notification above a
    // level key; a key the user just pressed still shows over one (it comes
    // back after).
    readonly property var priorities: ({
            level: 0,
            critical: 1,
            normal: 3,
            low: 4
        })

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
    // peek.fullscreen; the others wait (notifications) or are dropped (level
    // keys). A low notification never peeks over one.
    readonly property var fullscreenKinds: ({
            quiet: ["level", "critical"],
            all: ["level", "critical", "normal"],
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

    // A kind may peek now (the fullscreen rule)
    function allowed(kind: string): bool {
        return !IslandState.fullscreenWindow || fullscreenKinds[Settings.peekFullscreen].includes(kind);
    }

    // A level key: `kind` "volume" { level, muted }, "brightness" or
    // "keyboard" { level }. Refused over an open state (IslandState.peek).
    function level(kind: string, data: var): void {
        if (Settings.peek.level && allowed("level"))
            IslandState.peek(kind, data, -1, -1);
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

    // Peeks the best waiting notification when it may: over the rest notch
    // (or the summary, when it collapses), or over a notification peek of a
    // lower priority (that one goes back to the queue) or one
    // notifications.popups "replace" lets it replace (that one is done); a
    // critical one over the summary. It waits behind a level peek and an
    // open state. A summary with nothing left to stand for ends.
    function pick(): void {
        const mode = IslandState.mode;
        if (mode !== "rest" && mode !== "peek")
            return;
        const summary = mode === "peek" && IslandState.peekKind === "summary";
        if (summary && collapsible.length === 0) {
            IslandState.closeWith("dismissed");
            return;
        }
        const e = best();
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
