pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Notifications

import qs.services

// Which event peeks, and when: the one place for the peek rules. IslandState
// shows a peek; Notifications keeps the queue of notifications waiting to
// peek (with Do not disturb, muted apps and stack tags); shell.qml feeds the
// events in (level keys, status changes, the pairing request, the queue
// changing, the island at rest again).
//
// One peek at a time. A level key (volume, brightness, the keyboard light)
// shows at once, over any peek, and never waits: one that can't show now is
// dropped. A status change (the default output or the keyboard layout
// switched) never waits either: it takes the place of a level or status
// peek or a notification, and is dropped over a pairing request or a
// critical notification. An open Bluetooth pairing request that can be
// answered with a click peeks until it is answered, over any notification
// (also in Do not disturb and over a fullscreen window); a key or status
// peek showing first ends before it. Notifications wait in the queue and
// peek by priority, then in order; a higher one pushes the one showing
// aside, which goes back to the queue with the time it had left (a pairing
// peek pushed aside comes back while its request is open).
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

    // Lower goes first. The design ranks a critical notification (and a
    // pairing request) above a level key; a key the user just pressed still
    // shows over one (it comes back after). A pairing request goes before
    // a critical notification.
    readonly property var priorities: ({
            level: 0,
            pairing: 1,
            critical: 2,
            status: 3,
            normal: 4,
            low: 5
        })

    // Status peeks: the default output switched, the keyboard layout
    // switched
    readonly property var statusPeeks: ["output", "layout"]

    // Pairing requests (Bluez.requestKind) with a code to type here: they
    // open the network view (typing needs the keyboard); every other kind (a
    // code to confirm, a device pairing from its side, a service, a code
    // shown) is answered on the peek
    readonly property var entryKinds: ["passkey", "pin"]
    // ... and those that show a code to type on the device: nothing to
    // answer but Cancel
    readonly property var displayKinds: ["displayPasskey", "displayPin"]
    // ms the peek of a code shown for typing stays at most: nothing to answer
    // there, and BlueZ never ends such a request by itself
    readonly property int pairingCap: 60000
    // The pairing peek of the open request ended for good (its time ran out,
    // or it was dismissed): it doesn't come back for this request (the
    // network view still shows it)
    property bool pairingDone: false
    // A pairing request to peek: open, answerable on the peek, not done
    readonly property bool pairingWaiting: Bluez.requestKind !== "" && !entryKinds.includes(Bluez.requestKind) && !pairingDone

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
    // keys, status). A low notification never peeks over one; a pairing
    // request always does.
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

    // The priority of the peek showing (priorities), -1 at rest
    function shownPriority(): int {
        if (IslandState.mode !== "peek")
            return -1;
        const kind = IslandState.peekKind;
        if (IslandState.levelPeeks.includes(kind))
            return priorities.level;
        if (statusPeeks.includes(kind))
            return priorities.status;
        if (kind === "notification")
            return priorities[IslandState.peekData.entry ? kindOf(IslandState.peekData.entry) : "normal"];
        return priorities[kind === "summary" ? "normal" : kind];
    }

    // A status change: `kind` "output" { name, headphones } (the default
    // output switched to another device) or "layout" { name } (the keyboard
    // layout switched). Shows now or never (see the top).
    function status(kind: string, data: var): void {
        if (!Settings.peek.status || !allowed("status"))
            return;
        const shown = shownPriority();
        if (shown === priorities.level || shown === -1 || shown >= priorities.status)
            IslandState.peek(kind, data, Settings.peek.hold.status, -1);
    }

    // The pairing request changed (shell.qml): one that can be answered on
    // the peek peeks (pick), with the bar or a panel open the network view
    // opens on it, as it does for a code to type; one that ended takes its
    // peek with it
    function request(): void {
        pairingDone = false;
        const kind = Bluez.requestKind;
        if (kind === "") {
            if (IslandState.mode === "peek" && IslandState.peekKind === "pairing")
                IslandState.closeWith("dismissed");
        } else if (!entryKinds.includes(kind) && !open) {
            pick();
        } else {
            IslandState.open("network", false);
        }
    }

    // How the pairing peek ended (IslandState.peekEnded): its time ran out or
    // it was dismissed: not again for this request; else (pushed aside, the
    // island opened over it, a click opened the network view) it comes back
    // once the island is at rest, while the request is open
    function pairingEnded(reason: string): void {
        if (reason === "timeout" || reason === "dismissed")
            pairingDone = true;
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

    // Peeks the pairing request waiting, else the best waiting notification
    // when it may: over the rest notch (or the summary, when it collapses),
    // or over a notification peek of a lower priority (that one goes back to
    // the queue) or one notifications.popups "replace" lets it replace (that
    // one is done); a critical one over the summary. The pairing request
    // goes over any notification or status peek, but not while the pointer
    // holds it (a click meant for it must not land on Pair: shell.qml picks
    // again when the pointer leaves); both wait behind a level peek and an
    // open state, notifications also behind the pairing peek. A summary with
    // nothing left to stand for ends.
    function pick(): void {
        const mode = IslandState.mode;
        if (mode !== "rest" && mode !== "peek")
            return;
        if (pairingWaiting) {
            if (mode === "rest" || shownPriority() > priorities.pairing && !IslandState.peekHeld)
                IslandState.peek("pairing", {}, displayKinds.includes(Bluez.requestKind) ? pairingCap : 0, -1);
            return;
        }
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
