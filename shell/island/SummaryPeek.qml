import QtQuick

import qs.lib
import qs.services

// The summary peek's content (kind "summary"): the notifications waiting,
// collapsed into one (NotificationPeeks.collapsible, counted live). "4 new ·
// App, App" and the newest one's "Summary: body"; the bell leads, the right
// slot stays empty. A click opens the history.
PeekContent {
    readonly property var collapsed: NotificationPeeks.collapsible
    readonly property NotificationEntry newest: NotificationPeeks.newest
    readonly property var apps: collapsed.map(e => e.appName).filter((a, i, all) => a !== "" && all.indexOf(a) === i)

    title: [collapsed.length + " new"].concat(apps.length > 0 ? [apps.join(", ")] : []).join(" · ")
    tabularTitle: true
    line: newest ? [newest.summary, Markup.plain(newest.body)].filter(t => t !== "").join(": ") : ""
    slotShown: false
}
