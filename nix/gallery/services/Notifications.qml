pragma Singleton

import QtQuick
import Quickshell

// Gallery fixture for services/Notifications.qml: no notification server;
// the world's history as real NotificationEntry objects (their actions set
// through the gallery copy's `fixtureActions`), Do not disturb and mutes from
// the world. The text helpers are the real ones'. Nothing is sent or saved.
//
// world.notifications: { dnd, dndMinutes (until now + that; 0: until turned
// off), muted: [app key], history: [{ app, desktop, icon, summary, body,
// urgency ("low", "normal", "critical"), age (minutes), image, progress,
// actions: [{ id, text }], seen, copies (that many of it, default 1) }]
// (newest first), waiting: [index in the history] (the peek queue, in
// order) }
Singleton {
    id: root

    readonly property var config: Settings.notifications
    readonly property var data: Fixture.world.notifications ?? {}

    property list<NotificationEntry> entries: []
    readonly property list<NotificationEntry> history: entries.filter(e => e.inHistory)
    readonly property int unread: history.filter(e => !e.seen).length

    property list<NotificationEntry> queue: []
    property NotificationEntry showing: null
    property bool routeToHistory: false

    readonly property bool dnd: data.dnd ?? false
    readonly property real dndUntil: dnd && (data.dndMinutes ?? 0) > 0 ? Fixture.now.getTime() + data.dndMinutes * 60000 : 0
    readonly property list<string> mutedApps: data.muted ?? []

    signal arrived(NotificationEntry entry)
    signal withdrawn(NotificationEntry entry)
    signal repeated(NotificationEntry entry)

    // New entries whenever the world changes
    onDataChanged: rebuild()
    Component.onCompleted: rebuild()

    function rebuild(): void {
        const old = Array.from(entries);
        const urgencies = {
            low: 0,
            normal: 1,
            critical: 2
        };
        const made = [];
        (data.history ?? []).reduce((all, n) => all.concat(Array(n.copies ?? 1).fill(n)), []).forEach((n, i) => {
            made.push(entryComponent.createObject(root, {
                entryId: "gallery-" + i,
                appName: n.app ?? "",
                appIcon: n.icon ?? "",
                desktopEntry: n.desktop ?? "",
                summary: n.summary ?? "",
                body: n.body ?? "",
                urgency: urgencies[n.urgency ?? "normal"] ?? 1,
                time: Fixture.now.getTime() - (n.age ?? 0) * 60000,
                liveImage: n.image ? "file://" + n.image : "",
                progress: n.progress ?? -1,
                seen: n.seen ?? false,
                fixtureActions: (n.actions ?? []).map(a => ({
                            identifier: a.id,
                            text: a.text
                        }))
            }));
        });
        entries = made;
        queue = (data.waiting ?? []).map(i => made[i]).filter(e => e !== undefined);
        for (const e of old)
            e.destroy();
    }

    function preempts(e: NotificationEntry): bool {
        return false;
    }

    function take(e: NotificationEntry): NotificationEntry {
        return e;
    }

    function peekDuration(e: NotificationEntry): int {
        return 0;
    }

    function peekDone(e: NotificationEntry, reason: string, remaining: int): void {
    }

    function unqueue(list: var): void {
    }

    function dismiss(e: NotificationEntry): void {
    }

    function dismissGroup(key: string): void {
    }

    function clear(): void {
    }

    function invoke(e: NotificationEntry, id: string): bool {
        return false;
    }

    // Same as the real one
    function clickTarget(e: NotificationEntry): string {
        if (e === null)
            return "";
        const same = (want, have) => want === undefined || want.toLowerCase() === have.toLowerCase();
        const rule = config.clickOpens.find(r => same(r.app, e.appName) && same(r.summary, e.summary));
        return rule ? rule.open : "";
    }

    function markSeen(): void {
    }

    function latest(): NotificationEntry {
        return history.length > 0 ? history[0] : null;
    }

    function setDnd(on: bool, minutes: int): void {
    }

    function setDndUntilMorning(): void {
    }

    function muteApp(key: string): void {
    }

    function unmuteApp(key: string): void {
    }

    // Same as the real one
    function plainText(markup: string): string {
        const text = markup.replace(/<[^>]*>/g, "").replace(/&(#x[0-9a-f]+|#[0-9]+|amp|lt|gt|quot|apos);/gi, (m, c) => {
            const named = {
                amp: "&",
                lt: "<",
                gt: ">",
                quot: "\"",
                apos: "'"
            };
            if (c[0] !== "#")
                return named[c.toLowerCase()];
            const code = c[1] === "x" || c[1] === "X" ? parseInt(c.substring(2), 16) : parseInt(c.substring(1), 10);
            return code > 0 && code <= 0x10ffff ? String.fromCodePoint(code) : m;
        });
        return text.replace(/\s+/g, " ").trim();
    }

    // Same as the real one
    function styledText(markup: string): string {
        return markup.replace(/<img\b[^>]*>/gi, "").replace(/\n/g, "<br>");
    }

    function openLink(url: string): void {
    }

    property Component entryComponent: Component {
        NotificationEntry {}
    }
}
