.pragma library

// Rules the notifications view, Notifications and the gallery's
// Notifications share. An entry is a NotificationEntry (or anything of its
// shape: appKey, appName, appIcon, critical, time, body, progress).

// The newest first; with `criticalFirst`
// (notifications.history.criticalFirst) critical ones before all others. A
// new array.
function order(list, criticalFirst) {
    const rank = e => criticalFirst && e.critical ? 1 : 0;
    return Array.from(list).sort((a, b) => rank(b) - rank(a) || b.time - a.time);
}

// The history by app: [{ key, appName, appIcon, entries }], each group's
// entries in order(), the groups by their first entry the same way (the one
// with the newest entry first; with `criticalFirst` a group holding a
// critical one before the others)
function groups(history, criticalFirst) {
    const byKey = {};
    const out = [];
    for (const e of order(history, criticalFirst)) {
        let g = byKey[e.appKey];
        if (!g) {
            g = byKey[e.appKey] = {
                key: e.appKey,
                appName: e.appName,
                appIcon: e.appIcon,
                entries: []
            };
            out.push(g);
        }
        g.entries.push(e);
    }
    return out;
}

// What a group shows: all its entries while open (`open`: app key -> true),
// else its first
function shown(group, open) {
    return open[group.key] === true ? group.entries : group.entries.slice(0, 1);
}

// The entries the view shows, top to bottom: grouped, each group's shown();
// else all of them in order()
function visible(groups, open, grouped, criticalFirst) {
    if (!grouped)
        return order(groups.reduce((all, g) => all.concat(g.entries), []), criticalFirst);
    return groups.reduce((all, g) => all.concat(shown(g, open)), []);
}

// "now", "5m", "2h", "3d" from `time` to `now` (ms)
function age(now, time) {
    const s = (now - time) / 1000;
    if (s < 60)
        return "now";
    if (s < 3600)
        return Math.floor(s / 60) + "m";
    if (s < 86400)
        return Math.floor(s / 3600) + "h";
    return Math.floor(s / 86400) + "d";
}

// An entry's body as the view shows it: with a progress value, " · n%"
// after it (only the percent without a body)
function bodyLine(e) {
    const percent = e.progress >= 0 ? e.progress + "%" : "";
    return [e.body, percent].filter(s => s !== "").join(" · ");
}

// An action button's label (one of NotificationEntry.actions): its text;
// the default one without a text reads "Open"
function actionLabel(a) {
    return a.identifier === "default" && a.text === "" ? "Open" : a.text;
}

// An action button's kind (Button.kind): the default one primary
function actionKind(a) {
    return a.identifier === "default" ? "primary" : "secondary";
}

// A muted app's name and icon by its key (NotificationEntry.appKey): from its
// newest entry in `history`, else from `lookup(key)` (its desktop entry:
// { name, icon } or null), else the key itself and no icon. `icon` is a
// themed icon name; an icon that is a file comes as `image` (a file:// URL).
function appInfo(key, history, lookup) {
    let newest = null;
    for (const e of history) {
        if (e.appKey === key && (newest === null || e.time > newest.time))
            newest = e;
    }
    const entry = lookup(key);
    const name = newest?.appName || entry?.name || key;
    const icon = newest?.appIcon || entry?.icon || "";
    const file = icon.startsWith("/");
    return {
        name: name,
        icon: file ? "" : icon,
        image: file ? "file://" + icon : ""
    };
}

// The Do not disturb row's subtitle: "Off", "On until turned off", "On until
// HH:mm" today, else "On until ddd HH:mm". `until` in ms since the epoch (0:
// no end), `now` a Date.
function dndText(dnd, until, now) {
    if (!dnd)
        return "Off";
    if (until <= 0)
        return "On until turned off";
    const end = new Date(until);
    const sameDay = end.toDateString() === now.toDateString();
    return "On until " + Qt.formatDateTime(end, sameDay ? "HH:mm" : "ddd HH:mm");
}

// A Do not disturb step button's label (notifications.dnd.steps): "+15m",
// "+1h", "+1h 30m"
function stepLabel(minutes) {
    const h = Math.floor(minutes / 60);
    const m = minutes % 60;
    return "+" + [h > 0 ? h + "h" : "", m > 0 || h === 0 ? m + "m" : ""].filter(s => s !== "").join(" ");
}
