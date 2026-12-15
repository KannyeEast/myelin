pragma ComponentBehavior: Bound

import QtQuick

import qs.controls
import qs.island
import qs.lib
import qs.services
import qs.theme
import qs.widgets

import "History.js" as History

// The notification peek's content (kind "notification", data: the entry):
// its picture, else its app's icon, else a glyph for its kind; "App ·
// Summary" (in red when critical) and one line of the body. The right slot:
// progress and `+n` for the notifications waiting, or under the pointer the
// first two actions as buttons (the default one primary). A click runs the
// default (else the first) action with peek.click "action", else opens the
// state its notifications.clickOpens rule names (else the notifications
// view, with this entry selected: Notifications.focusId); a right-click
// dismisses it (out of the history too). Empty once the notification is
// gone while the peek fades out.
PeekContent {
    id: root

    // The notification on the peek; follows the app's updates while it
    // shows, null once it is gone
    readonly property NotificationEntry entry: info.entry ?? null
    // The actions under the pointer: the first two
    readonly property var actions: hovered && entry ? Array.from(entry.actions).slice(0, 2) : []
    readonly property bool progressShown: actions.length === 0 && (entry?.progress ?? -1) >= 0
    readonly property bool countShown: actions.length === 0 && Notifications.queue.length > 0

    present: entry !== null
    title: entry ? [entry.appName, entry.summary].filter(t => t !== "").join(" · ") : ""
    titleColor: entry?.critical ? Theme.bad : Theme.ink
    line: entry ? Markup.plain(entry.body) : ""
    leadImage: entry?.image ?? ""
    leadIcon: entry?.appIcon ?? ""
    leadApp: entry?.appName ?? ""
    slotShown: progressShown || countShown || actions.length > 0

    function clicked(): bool {
        if (Settings.peek.click === "action" && Notifications.invoke(entry, "")) {
            IslandState.closeWith("clicked");
            return true;
        }
        const id = entry?.entryId ?? "";
        IslandState.openPeekTarget(Notifications.clickTarget(entry));
        // The notifications view opened (its own target, or the fallback for
        // a target that can't open): it selects this entry
        if (IslandState.mode === "notifications")
            Notifications.focusId = id;
        return true;
    }

    function rightClicked(): void {
        Notifications.dismiss(entry);
    }

    // One of its actions (a button under the pointer)
    function act(id: string): void {
        if (Notifications.invoke(entry, id))
            IslandState.closeWith("clicked");
    }

    Track {
        visible: root.progressShown
        implicitWidth: Theme.peekProgressWidth
        color: Theme.hover
        value: (root.entry?.progress ?? 0) / 100
    }

    Pill {
        visible: root.countShown
        text: "+" + Notifications.queue.length
    }

    Repeater {
        model: root.actions

        Button {
            required property var modelData

            kind: History.actionKind(modelData)
            text: History.actionLabel(modelData)
            onClicked: root.act(modelData.identifier)
        }
    }
}
