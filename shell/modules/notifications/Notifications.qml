pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.Notifications

import qs.services

import "History.js" as History

// The notification server (org.freedesktop.Notifications, through Quickshell's
// NotificationServer): the history, the queue of peeks, Do not disturb and
// muted apps. Quickshell only receives; timeouts, history, queue and rules
// live here. The notifications' peek source (NotificationSource) picks which
// waiting one peeks and when, takes it with take() and tells how its peek
// ended through peekDone().
//
// Only one server can own the bus name: another one (mako, dunst, or its D-Bus
// activation file) must be gone first; Quickshell takes the name over when
// the other one leaves. With the notifications module off at start
// (notifications.enable) nothing creates this singleton: the shell never
// takes the name. Turned off at run time, nothing reaches the shell any
// more, but Quickshell keeps the name (its server is one per process, never
// unregistered) until the shell restarts: notifications sent meanwhile are
// accepted and dropped.
Singleton {
    id: root

    readonly property var config: Settings.notifications

    // Every entry, newest first (an update keeps a progress notification in
    // its place): the history and the transient ones that only peek
    // (inHistory false)
    property list<NotificationEntry> entries: []
    readonly property list<NotificationEntry> history: entries.filter(e => e.inHistory)
    readonly property int unread: history.filter(e => !e.seen).length

    // Waiting to peek, in order of arrival (one pushed aside goes back to the
    // front); the island picks from it by priority
    property list<NotificationEntry> queue: []
    // On the peek right now (take() sets it, peekDone() clears it)
    property NotificationEntry showing: null

    // Do not disturb, and until when (ms since the epoch; 0 = until turned off)
    property bool dnd: false
    property real dndUntil: 0
    // The entry a click on its peek opened the notifications view for
    // (NotificationPeek sets it, the view selects that entry and clears it);
    // "" otherwise
    property string focusId: ""
    // Muted app keys (NotificationEntry.appKey); muted apps go to the history
    // without a peek
    property list<string> mutedApps: []
    // Non-critical ones go to the history without a peek, and the waiting
    // ones leave the queue (NotificationSource sets it)
    property bool routeToHistory: false

    // A notification was added (after the rules ran)
    signal arrived(NotificationEntry entry)
    // The entry showing on the peek went away (dismissed, withdrawn by its
    // app, replaced by a stack tag): its peek should end
    signal withdrawn(NotificationEntry entry)
    // The same notification came again: the peek showing it gets its full
    // time again
    signal repeated(NotificationEntry entry)

    property int counter: 0
    property bool loaded: false

    // ---- Interface for the island ----

    // `e` (from the queue) should take the place of the notification peek
    // showing now: "replace" mode, but a non-critical one never pushes a
    // critical one away
    function preempts(e: NotificationEntry): bool {
        return config.popups === "replace" && showing !== null && e !== null && (e.critical || !showing.critical);
    }

    // Takes `e` (from the queue) off the queue; it is `showing` until
    // peekDone(). Its remaining time is used up (the island reads it first).
    function take(e: NotificationEntry): NotificationEntry {
        if (e === null || !queue.includes(e))
            return null;
        // "replace": the one on the peek gives way. Its peekEnded comes after
        // `showing` moved on, so peekDone() won't see it: finish it here
        // (stays in the history if it is there, else it goes).
        if (showing !== null) {
            const old = showing;
            showing = null;
            if (!old.inHistory)
                removeEntry(old, "dismiss");
        }
        queue = queue.filter(x => x !== e);
        e.remaining = -1;
        showing = e;
        return e;
    }

    // The timeout `e` asks for, in ms, 0 = none. Critical ones keep the
    // critical timeout (requirements: they stay until dismissed); others may
    // take the app's own.
    function timeoutOf(e: NotificationEntry): int {
        const t = config.timeout;
        if (e.critical)
            return t.critical;
        if (config.respectAppTimeout && e.expireTimeout >= 0)
            return e.expireTimeout;
        return e.urgency === NotificationUrgency.Low ? t.low : t.normal;
    }

    // ms the peek of `e` shows (its full time), 0 = until clicked or
    // dismissed. One pushed aside first shows what it had left
    // (NotificationEntry.remaining).
    function peekDuration(e: NotificationEntry): int {
        const ms = timeoutOf(e);
        if (ms > 0 || e.critical || config.stickyNormal === "stay")
            return ms;
        const normal = config.timeout.normal;
        return normal > 0 ? normal : Settings.defaults.notifications.timeout.normal;
    }

    // Without a timeout of its own; under history.keep "timeout" it stays in
    // the history after its peek
    function sticky(e: NotificationEntry): bool {
        return timeoutOf(e) === 0;
    }

    // How the peek of `e` ended (IslandState.peekEnded reasons), and the ms it
    // had left
    function peekDone(e: NotificationEntry, reason: string, remaining: int): void {
        if (e === null || e !== showing)
            return;
        showing = null;
        switch (reason) {
        case "replaced":
        case "opened":
            // Back to the front of the queue with the time it had left, when
            // it may still peek; opening the notifications view empties the
            // queue right after (markSeen)
            if (mayPeek(e)) {
                e.remaining = remaining;
                queue = [e, ...queue];
            } else if (!e.inHistory) {
                removeEntry(e, "dismiss");
            }
            break;
        case "clicked":
            // Its action ran or its state opened: seen, and done peeking
            e.seen = true;
            if (!e.inHistory)
                removeEntry(e, "dismiss");
            else
                saveHistory();
            break;
        case "timeout":
            if (!e.inHistory)
                removeEntry(e, "expire");
            else if (config.history.keep === "timeout" && !sticky(e))
                removeEntry(e, "expire");
            break;
        default:
            if (!e.inHistory)
                removeEntry(e, "dismiss");
        }
        // prune() spares the entry on the peek; it may be over the cap now
        prune();
    }

    // ---- Actions ----

    // Dismisses one: out of the history, and closed on D-Bus if it lives
    function dismiss(e: NotificationEntry): void {
        if (e !== null && entries.includes(e))
            removeEntry(e, "dismiss");
    }

    function dismissGroup(key: string): void {
        removeMany(entries.filter(e => e.inHistory && e.appKey === key));
    }

    function clear(): void {
        removeMany(history);
    }

    // Runs an action: `id` or, if empty, the "default" one, else the first.
    // The app's notification closes itself unless it is resident (Quickshell's
    // invoke() does that; a second dismiss would fail). Returns false without
    // actions.
    function invoke(e: NotificationEntry, id: string): bool {
        if (e === null || !e.live)
            return false;
        const actions = e.actions;
        let action = null;
        for (const a of actions) {
            if (a.identifier === (id || "default"))
                action = a;
        }
        if (action === null && id === "" && actions.length > 0)
            action = actions[0];
        if (action === null)
            return false;
        e.seen = true;
        action.invoke();
        return true;
    }

    // A notification from the shell itself (a launch that failed, and what
    // posts through Bus.notify, both wired in Main.qml): { appName, icon
    // (an icon name or an image file), summary, body, urgency, transient
    // (only peeks: not in the history, never saved) }. Otherwise it peeks and stays in the history like one that
    // came over D-Bus, made the way restored ones are (no link, no actions).
    function post(d: var): void {
        const now = Date.now();
        const icon = str(d.icon);
        const e = made({
            id: `${now}-${++counter}`,
            appName: d.appName,
            appIcon: iconName(icon),
            summary: d.summary,
            body: d.body,
            urgency: d.urgency,
            time: now
        });
        const file = filePath(icon);
        e.liveImage = file !== "" ? "file://" + file : "";
        e.inHistory = d.transient !== true;
        if (!e.inHistory && !mayPeek(e)) {
            e.destroy();
            return;
        }
        add(e, -1);
    }

    // The state a click on the peek of `e` opens when it has no actions: the
    // `open` of the first notifications.clickOpens rule whose app (appName) and
    // summary match, whole text and any case (a rule without one matches any
    // value of it); "" when none does. IslandState checks the name.
    function clickTarget(e: NotificationEntry): string {
        if (e === null)
            return "";
        const same = (want, have) => want === undefined || want.toLowerCase() === have.toLowerCase();
        const rule = config.clickOpens.find(r => same(r.app, e.appName) && same(r.summary, e.summary));
        return rule ? rule.open : "";
    }

    // The notifications view opened: all seen, nothing left to peek
    function markSeen(): void {
        for (const e of entries)
            e.seen = true;
        const dropped = queue;
        queue = [];
        removeMany(dropped.filter(e => !e.inHistory));
        saveHistory();
    }

    // The newest: the one on the peek, else the newest in the history
    function latest(): NotificationEntry {
        return showing ?? (history.length > 0 ? history[0] : null);
    }

    // The view's switch and IPC `dnd`: on for notifications.dnd.duration
    // minutes (0: until turned off), or off
    function toggleDnd(): void {
        setDnd(!dnd, config.dnd.duration);
    }

    // minutes > 0: for that long; 0: until turned off
    function setDnd(on: bool, minutes: int): void {
        dndUntilTime(on, on && minutes > 0 ? Date.now() + minutes * 60000 : 0);
    }

    // The view's step buttons (notifications.dnd.steps): `minutes` more. On
    // with an end: that end plus them (from now once the end has passed: the
    // minute tick ends it up to a minute late); off or on until turned off:
    // on until now plus them
    function addDnd(minutes: int): void {
        const from = dnd && dndUntil > 0 ? Math.max(dndUntil, Date.now()) : Date.now();
        dndUntilTime(true, from + minutes * 60000);
    }

    // The view's minus button (the first notifications.dnd.steps entry), on
    // with an end only: `minutes` less; an end at or before now turns it off
    function subtractDnd(minutes: int): void {
        if (!dnd || dndUntil <= 0)
            return;
        const until = dndUntil - minutes * 60000;
        if (until <= Date.now())
            setDnd(false, 0);
        else
            dndUntilTime(true, until);
    }

    // Until the next notifications.dnd.morning (HH:MM; the view's "Until
    // HH:MM" button while it is set)
    function setDndUntilMorning(): void {
        const [h, m] = config.dnd.morning.split(":").map(Number);
        const until = new Date();
        until.setHours(h, m, 0, 0);
        if (until.getTime() <= Date.now())
            until.setDate(until.getDate() + 1);
        dndUntilTime(true, until.getTime());
    }

    // Turning it on drops the waiting peeks it holds back
    function dndUntilTime(on: bool, until: real): void {
        dnd = on;
        dndUntil = on ? until : 0;
        dropHeldBack();
        saveState();
    }

    function muteApp(key: string): void {
        if (key === "" || mutedApps.includes(key))
            return;
        mutedApps = [...mutedApps, key];
        dropHeldBack();
        saveState();
    }

    onRouteToHistoryChanged: dropHeldBack()

    // Out of the queue without a peek: kept in the history, a transient one
    // dismissed
    function unqueue(list: var): void {
        const gone = new Set(list);
        queue = queue.filter(e => !gone.has(e) || keepOutOfQueue(e));
    }

    function unmuteApp(key: string): void {
        mutedApps = mutedApps.filter(k => k !== key);
        saveState();
    }

    // A muted app's { name, icon, image } (History.appInfo): its newest
    // entry's, else its desktop entry's, else its key
    function appInfo(key: string): var {
        return History.appInfo(key, history, k => {
            const d = DesktopEntries.heuristicLookup(k);
            return d ? {
                name: d.name,
                icon: d.icon
            } : null;
        });
    }

    // Body markup for a StyledText label: line breaks kept, images out (an
    // <img> could load any file or URL)
    function styledText(markup: string): string {
        return markup.replace(/<img\b[^>]*>/gi, "").replace(/\n/g, "<br>");
    }

    // Links in a body open only for these schemes, with xdg-open in a scope
    // of their own (Launch), so a browser started by the click outlives a
    // restart of the shell
    function openLink(url: string): void {
        if (/^(https?|mailto):/i.test(url))
            Launch.run(["xdg-open", url], {
                id: "xdg-open",
                name: "xdg-open"
            });
    }

    // ---- Inside ----

    // Leaves the queue; an entry that is only there to peek goes entirely.
    // Returns false (for filter()).
    function keepOutOfQueue(e: NotificationEntry): bool {
        if (!e.inHistory)
            Qt.callLater(() => root.dismiss(e));
        return false;
    }

    // Peeks at all? Not under Do not disturb (critical ones may), not for a
    // muted app, not while routed to the history (critical ones may)
    function mayPeek(e: NotificationEntry): bool {
        if (mutedApps.includes(e.appKey))
            return false;
        if (routeToHistory && !e.critical)
            return false;
        return !dnd || e.critical && config.dnd.allowCritical;
    }

    // The waiting ones that may no longer peek leave the queue
    function dropHeldBack(): void {
        queue = queue.filter(e => mayPeek(e) || keepOutOfQueue(e));
    }

    // A new peek of `e` (it came, or came again), with its full time
    function enqueue(e: NotificationEntry, at: int): void {
        e.remaining = -1;
        if (config.popups === "replace") {
            for (const x of queue)
                keepOutOfQueue(x);
            queue = [e];
            return;
        }
        const q = queue.slice();
        q.splice(at >= 0 ? at : q.length, 0, e);
        // Full: the oldest non-critical one waits in the history only
        if (q.length > config.queueMax) {
            const i = q.findIndex(x => !x.critical && x !== e);
            if (i >= 0) {
                const [dropped] = q.splice(i, 1);
                if (!dropped.inHistory)
                    Qt.callLater(() => root.dismiss(dropped));
            }
        }
        queue = q;
    }

    // Takes `e` out of everything. how: "silent" (the app's notification is
    // closing already: never call dismiss() or expire() from its closed()),
    // "dismiss" or "expire" (closes it on D-Bus). The live link goes first,
    // so the closed() this causes finds nothing left to do.
    function removeEntry(e: NotificationEntry, how: string): void {
        const n = e.notif;
        e.notif = null;
        entries = entries.filter(x => x !== e);
        queue = queue.filter(x => x !== e);
        if (showing === e) {
            showing = null;
            withdrawn(e);
        }
        store.deleteImage(e.imageFile);
        if (n !== null && how === "dismiss")
            n.dismiss();
        else if (n !== null && how === "expire")
            n.expire();
        e.destroy();
        saveHistory();
    }

    // Many at once (clear all, a group): one model change, not one per entry
    function removeMany(list: var): void {
        if (list.length === 0)
            return;
        const gone = new Set(list);
        const live = [];
        for (const e of list) {
            if (e.notif !== null)
                live.push(e.notif);
            e.notif = null;
            store.deleteImage(e.imageFile);
        }
        entries = entries.filter(x => !gone.has(x));
        queue = queue.filter(x => !gone.has(x));
        if (showing !== null && gone.has(showing)) {
            const s = showing;
            showing = null;
            withdrawn(s);
        }
        for (const n of live)
            n.dismiss();
        for (const e of list)
            e.destroy();
        saveHistory();
    }

    // A file path from an image or icon value, "" if it is none.
    // "image://icon//x.png" (Quickshell's image-path), "file:///x.png", "/x.png".
    function filePath(v: string): string {
        if (v.startsWith("image://icon/"))
            v = v.substring(13);
        if (v.startsWith("file://"))
            return decodeURIComponent(v.substring(7));
        return v.startsWith("/") ? v : "";
    }

    // An icon name from an image or icon value, "" if it is a file or a URL
    function iconName(v: string): string {
        if (v.startsWith("image://icon/"))
            v = v.substring(13);
        return v === "" || v.startsWith("/") || v.includes("://") ? "" : v;
    }

    // Copies the app's notification into the entry. image and app_icon both
    // may be an image: Quickshell's image-data URL (image://qsimage/..., dies
    // with the notification), a file (screenshot tools send it as app_icon) or
    // an icon name.
    function fill(e: NotificationEntry, n: Notification): void {
        const hints = n.hints;
        const image = n.image;
        const imageFile = filePath(image);
        const iconFile = filePath(n.appIcon);
        e.appName = n.appName;
        e.appIcon = iconName(n.appIcon) || iconName(image);
        e.desktopEntry = n.desktopEntry;
        e.summary = n.summary;
        e.body = n.body;
        e.urgency = n.urgency;
        e.expireTimeout = n.expireTimeout;
        e.resident = n.resident;
        e.liveImage = image.startsWith("image://qsimage/") ? image : imageFile !== "" ? "file://" + imageFile : iconFile !== "" ? "file://" + iconFile : "";
        const value = hints.value;
        e.progress = config.progress && typeof value === "number" && value >= 0 ? Math.min(100, Math.round(value)) : -1;
        e.stackTag = String(hints["x-canonical-private-synchronous"] ?? hints["x-dunst-stack-tag"] ?? "");
    }

    function saveImage(e: NotificationEntry): void {
        if (!e.inHistory || e.liveImage === "")
            return;
        const old = e.imageFile;
        store.saveImage(e.liveImage, `${e.entryId}-${++counter}`, path => {
            // The entry may have gone meanwhile
            if (!root.entries.includes(e)) {
                store.deleteImage(path);
                return;
            }
            e.imageFile = path;
            if (old !== "" && old !== path)
                store.deleteImage(old);
            root.saveHistory();
        });
    }

    function receive(n: Notification): void {
        const key = n.desktopEntry !== "" ? n.desktopEntry : n.appName;
        const now = Date.now();

        // The same again within the window: dropped (untracked, so
        // Quickshell closes it), the one showing gets its time again
        if (config.dedupeWindow > 0) {
            const same = entries.find(x => x.appKey === key && x.summary === n.summary && x.body === n.body && x.urgency === n.urgency && now - x.time < config.dedupeWindow);
            if (same) {
                // Its next peek gets its full time
                same.remaining = -1;
                if (same === showing)
                    repeated(same);
                return;
            }
        }

        const e = entryComponent.createObject(root, {
            entryId: `${now}-${++counter}`,
            time: now,
            inHistory: !n.transient || config.history.transient
        });
        fill(e, n);

        // Transient and not going to peek: nothing to keep
        if (!e.inHistory && !mayPeek(e)) {
            e.destroy();
            return;
        }
        n.tracked = true;
        e.notif = n;
        e.updated.connect(changes => root.update(e, changes));
        e.closed.connect(() => root.removeEntry(e, "silent"));

        // A stack tag replaces the earlier one of the same app: it goes
        // silently, the new one takes its place in the queue or on the peek
        let at = -1;
        if (config.stackTags && e.stackTag !== "") {
            const old = entries.find(x => x.live && x.appKey === e.appKey && x.stackTag === e.stackTag);
            if (old) {
                at = old === showing ? 0 : queue.indexOf(old);
                removeEntry(old, "dismiss");
            }
        }

        add(e, at);
    }

    // A new entry in: first in the list, into the queue at `at` (-1: the
    // end) when it may peek, its image saved, the history pruned and saved
    function add(e: NotificationEntry, at: int): void {
        entries = [e, ...entries];
        if (mayPeek(e))
            enqueue(e, at);
        saveImage(e);
        prune();
        saveHistory();
        arrived(e);
    }

    // The app changed it in place (replaces_id): new text, progress or image.
    // New text moves it to the top with a new time, except while it carries
    // a progress value (a download counting up stays where it is).
    function update(e: NotificationEntry, changes: var): void {
        const n = e.notif;
        if (n === null)
            return;
        const summaryChanged = n.summary !== e.summary;
        const textChanged = summaryChanged || n.body !== e.body;
        fill(e, n);
        if (changes.image)
            saveImage(e);
        if (textChanged) {
            e.seen = false;
            // New text: its next peek gets its full time
            e.remaining = -1;
            if (e.progress < 0) {
                e.time = Date.now();
                // Newest first again
                entries = [e, ...entries.filter(x => x !== e)];
            }
        }
        if (e === showing) {
            // Shown already: a new text gets the full time
            if (textChanged)
                repeated(e);
        } else if (!queue.includes(e) && mayPeek(e)) {
            const mode = config.repeekOnUpdate;
            // A progress change alone never peeks again
            if (mode === "always" && (textChanged || changes.image || changes.other) || mode === "summary" && summaryChanged)
                enqueue(e, -1);
        }
        saveHistory();
    }

    // history.max and history.maxAgeDays; the entry on the peek stays
    // until its peek ends
    function prune(): void {
        const days = config.history.maxAgeDays;
        const oldest = days > 0 ? Date.now() - days * 86400000 : 0;
        const kept = history;
        const drop = kept.filter((e, i) => i >= config.history.max || e.time < oldest);
        removeMany(drop.filter(e => e !== showing));
    }

    function checkDnd(): void {
        if (dnd && dndUntil > 0 && Date.now() >= dndUntil)
            setDnd(false, 0);
    }

    function saveHistory(): void {
        if (!loaded)
            return;
        store.saveHistory(history.map(e => ({
                    id: e.entryId,
                    appName: e.appName,
                    appIcon: e.appIcon,
                    desktopEntry: e.desktopEntry,
                    summary: e.summary,
                    body: e.body,
                    urgency: e.urgency,
                    time: e.time,
                    imageFile: e.imageFile,
                    progress: e.progress,
                    seen: e.seen
                })));
    }

    function saveState(): void {
        store.saveState({
            dnd: dnd,
            dndUntil: dndUntil,
            muted: mutedApps
        });
    }

    function str(v: var): string {
        return typeof v === "string" ? v : "";
    }

    // An entry without a link from saved or posted values (the history
    // file's form: id, appName, appIcon, ...); anything missing or of the
    // wrong type gets its default
    function made(d: var): NotificationEntry {
        return entryComponent.createObject(root, {
            entryId: d.id,
            appName: str(d.appName),
            appIcon: str(d.appIcon),
            desktopEntry: str(d.desktopEntry),
            summary: str(d.summary),
            body: str(d.body),
            urgency: typeof d.urgency === "number" ? d.urgency : NotificationUrgency.Normal,
            time: typeof d.time === "number" ? d.time : 0,
            imageFile: str(d.imageFile).startsWith(store.imageDir + "/") ? d.imageFile : "",
            progress: typeof d.progress === "number" ? d.progress : -1,
            seen: d.seen === true
        }) as NotificationEntry;
    }

    // Restored entries go after the ones that came in meanwhile; no link,
    // no actions
    function restore(list: var): void {
        const have = new Set(entries.map(e => e.entryId));
        const restored = [];
        for (const d of list) {
            if (typeof d !== "object" || d === null || typeof d.id !== "string" || have.has(d.id))
                continue;
            restored.push(made(d));
        }
        entries = [...entries, ...restored].sort((a, b) => b.time - a.time);
        loaded = true;
        prune();
        store.sweepImages(entries.map(e => e.imageFile).filter(f => f !== ""));
        saveHistory();
    }

    // Timed Do not disturb ends on the minute tick (a long one-shot timer
    // would stop during suspend)
    Connections {
        target: Clock

        function onNowChanged(): void {
            root.checkDnd();
        }
    }

    readonly property bool persist: config.history.persist

    // Switched on: write what there is (once the store has the new value);
    // off: the store deletes the files, the entries forget their copies
    onPersistChanged: {
        if (persist) {
            Qt.callLater(saveHistory);
        } else {
            for (const e of entries)
                e.imageFile = "";
        }
    }

    NotificationStore {
        id: store

        persist: root.persist
        onHistoryLoaded: list => root.restore(list)
        onStateLoaded: state => {
            root.dnd = state.dnd === true;
            root.dndUntil = typeof state.dndUntil === "number" ? state.dndUntil : 0;
            // An array arrives here as a list (through the signal), not an Array
            const muted = state.muted;
            root.mutedApps = typeof muted === "object" && muted !== null && typeof muted.length === "number" ? Array.from(muted).filter(k => typeof k === "string") : [];
            root.checkDnd();
        }
    }

    property Component entryComponent: Component {
        NotificationEntry {}
    }

    // Only while the module is on (the singleton outlives a module turned
    // off at run time): nothing is received, queued or kept while it is off
    LazyLoader {
        active: Settings.moduleOn("notifications")

        NotificationServer {
            // The history file covers a reload; carrying the old generation's
            // objects over too would give each of them a second entry
            keepOnReload: false
            actionsSupported: true
            imageSupported: true
            bodyMarkupSupported: true
            // The history view's links open (http, https, mailto)
            bodyHyperlinksSupported: true
            // The history keeps them after the peek
            persistenceSupported: true

            onNotification: n => root.receive(n)
        }
    }
}
