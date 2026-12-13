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

    // Peeks the best waiting notification when it may: over the rest notch,
    // or over a notification peek of a lower priority (that one goes back
    // to the queue) or one notifications.popups "replace" lets it replace
    // (that one is done). It waits behind a level peek and an open state.
    function pick(): void {
        const mode = IslandState.mode;
        if (mode !== "rest" && mode !== "peek")
            return;
        const e = best();
        if (e === null)
            return;
        if (mode === "rest") {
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
