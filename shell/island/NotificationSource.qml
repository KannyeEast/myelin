import QtQuick
import Quickshell

import qs.registry
import qs.services

// The notifications waiting (Notifications.queue, with Do not disturb, muted
// apps and stack tags) as a peek source (shell.qml makes one): kinds
// notification and summary. The best waiting one (best()) ranks by its own
// kind (critical, normal, low: NotificationPeeks.kindOf) and may show over a
// fullscreen window by its own kind's class. They peek by priority, then in
// order; a higher one pushes the one showing aside, which goes back to the
// queue with the time it had left (Notifications.peekDone).
//
// More non-critical notifications waiting than peek.collapse collapse into
// one summary peek (decided when the next peek is picked: until then the one
// showing counts them as +n). It leaves them in the queue and counts them
// live (NotificationPeeks.collapsible); when it times out, is dismissed or
// clicked they leave the queue (they stay in the history); one pushed aside
// comes back with the time it had left. Critical ones never collapse, nor
// with notifications.popups "replace".
PeekSource {
    id: root

    // ms the summary had left when it was pushed aside; -1: none. Gone once
    // too few are left to collapse: the next summary is a new one.
    property int summaryLeft: -1
    // Non-critical notifications go to the history without a peek:
    // peek.notifications is off, or something is open under peek.whileOpen
    // "history"
    readonly property bool routeToHistory: !Settings.peek.notifications || Settings.peek.whileOpen === "history" && Peeks.open

    kinds: ["notification", "summary"]
    bestRank: {
        const e = best();
        return e === null ? -1 : Peeks.priorities[NotificationPeeks.kindOf(e)];
    }

    // A notification peek ranks by its notification's kind; one whose
    // notification is gone and the summary by their PeekSpec's rank
    function rankOf(kind: string, data: var): int {
        return Peeks.priorities[kind === "notification" && data.entry ? NotificationPeeks.kindOf(data.entry) : PeekKinds.byKind(kind)?.rank];
    }

    // best() takes only the ones that may peek now
    function mayShow(): bool {
        return true;
    }

    // The waiting notification to peek next, or null: the first of the
    // highest priority among those that may peek now
    function best(): NotificationEntry {
        let pick = null;
        for (const e of Notifications.queue) {
            if (Peeks.allowed(NotificationPeeks.kindOf(e)) && (pick === null || Peeks.priorities[NotificationPeeks.kindOf(e)] < Peeks.priorities[NotificationPeeks.kindOf(pick)]))
                pick = e;
        }
        return pick;
    }

    // Peeks the best waiting notification when it may: over the rest notch
    // (or the summary, when it collapses), or over a notification peek of a
    // lower priority (that one goes back to the queue) or one
    // notifications.popups "replace" lets it replace (that one is done); a
    // critical one over the summary. A summary with nothing left to stand
    // for ends.
    function turn(): void {
        const mode = IslandState.mode;
        const e = best();
        const summary = mode === "peek" && IslandState.peekKind === "summary";
        if (summary && NotificationPeeks.collapsible.length === 0) {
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
        } else if (Peeks.priorities[NotificationPeeks.kindOf(e)] < Peeks.priorities[NotificationPeeks.kindOf(shown)]) {
            show(e);
        }
    }

    // The best waiting one, `e`, would show: the queue collapses into the
    // summary instead (peek.collapse 0: never)
    function collapses(e: NotificationEntry): bool {
        const max = Settings.peek.collapse;
        return !e.critical && max > 0 && NotificationPeeks.collapsible.length > max && Notifications.config.popups !== "replace";
    }

    // The summary peek, for as long as its newest notification would peek
    // (or what it had left when it was pushed aside)
    function showSummary(): void {
        IslandState.peek("summary", {}, Notifications.peekDuration(NotificationPeeks.newest), summaryLeft);
        summaryLeft = -1;
    }

    // How the summary peek ended: pushed aside (or under an opened state
    // with peek.whileOpen "after") it keeps its notifications waiting and
    // the time it had left; else (timeout, dismissed, clicked) they leave
    // the queue and stay in the history. Opened under "history", the queue
    // goes to the history anyway.
    function summaryDone(reason: string, remaining: int): void {
        if (reason === "replaced" || reason === "opened" && Settings.peek.whileOpen === "after") {
            summaryLeft = remaining > 0 ? remaining : -1;
            return;
        }
        summaryLeft = -1;
        Notifications.unqueue(NotificationPeeks.collapsible);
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

    // A notification peek pushed away by another peek or an opened state
    // comes back later with the time it had left (Notifications.peekDone);
    // the summary's notifications leave the queue or keep waiting
    // (summaryDone)
    onEnded: (kind, data, reason, remaining) => {
        if (kind === "notification")
            Notifications.peekDone(data.entry ?? null, reason, remaining);
        else if (kind === "summary")
            summaryDone(reason, remaining);
    }

    // While the bar or a panel is open (peek.whileOpen "history") or
    // peek.notifications is off, non-critical ones go to the history
    Binding {
        target: Notifications
        property: "routeToHistory"
        value: root.routeToHistory
    }

    // Also keeps the Notifications singleton (the server) loaded from the start
    Connections {
        target: Notifications

        // Any change: a critical one may arrive behind waiting ones
        function onQueueChanged(): void {
            Peeks.pickLater();
        }
        // Dismissed, withdrawn by its app or replaced by a stack tag
        function onWithdrawn(entry: NotificationEntry): void {
            if (IslandState.mode === "peek" && IslandState.peekKind === "notification" && IslandState.peekData.entry === entry)
                IslandState.closeWith("dismissed");
        }
        function onRepeated(entry: NotificationEntry): void {
            if (IslandState.mode === "peek" && IslandState.peekData.entry === entry)
                IslandState.restartPeek();
        }
    }

    Connections {
        target: NotificationPeeks

        function onCollapsibleChanged(): void {
            if (NotificationPeeks.collapsible.length <= Settings.peek.collapse)
                root.summaryLeft = -1;
        }
    }

    Connections {
        target: IslandState

        function onModeChanged(): void {
            if (IslandState.mode === "notifications")
                Notifications.markSeen();
        }
        // The fullscreen window went away: what waited not too long peeks
        // now (Peeks picks)
        function onFullscreenWindowChanged(): void {
            if (!IslandState.fullscreenWindow)
                root.leftFullscreen();
        }
    }
}
