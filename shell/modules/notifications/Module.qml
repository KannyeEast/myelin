// Notifications: the shell is the notification server
// (org.freedesktop.Notifications): notifications peek (their peek source and
// the notification and summary peeks), wait in a queue and go to a history,
// the Notifications panel with the dock's bell, Do not disturb and muted
// apps, the `notifications` IPC target, and the notifications the shell
// itself posts (a launch that failed, Bus.notify).
import QtQuick

import qs.registry

ModuleSpec {
    name: "notifications"
    deps: ["xdg-utils", "findutils"]
    settings: [
        Key {
            key: "notifications.enable"
            value: true
            label: "Notifications"
            doc: "the shell is the notification server (org.freedesktop.Notifications): the notifications' "
                + "peeks, the Notifications panel with the dock's bell, the history, Do not disturb, the "
                + "`notifications` IPC target and the shell's own notifications (a launch or a Wi-Fi join "
                + "that failed, a low battery). `false` leaves notifications to another daemon (mako, dunst); the NixOS "
                + "module then installs no D-Bus activation for the name. See Notifications."
        },
        Key {
            key: "notifications.popups"
            value: "queue"
            oneOf: ["queue", "replace"]
            label: "Peeks"
            doc: "`\"queue\"` (one peek at a time, the others wait) or `\"replace\"` (a new one replaces "
                + "the one showing; a non-critical one never replaces a critical one)."
        },
        Key {
            key: "notifications.queueMax"
            value: 32
            min: 1
            integer: true
            label: "Queue size"
            doc: "most peeks waiting (at least 1); when full, the oldest non-critical one stays in the "
                + "history only."
        },
        Key {
            key: "notifications.respectAppTimeout"
            value: true
            label: "App's own timeout"
            doc: "an app's own timeout wins over `timeout` (not for critical ones)."
        },
        Key {
            key: "notifications.timeout.low"
            value: 2500
            min: 0
            unit: "ms"
            label: "Low"
            doc: "ms the peek of a low-urgency notification shows (2.5 s); 0: until clicked or dismissed "
                + "(only with `stickyNormal: \"stay\"`)."
        },
        Key {
            key: "notifications.timeout.normal"
            value: 5000
            min: 0
            unit: "ms"
            label: "Normal"
            doc: "ms the peek of a normal notification shows (5 s); 0: until clicked or dismissed (only "
                + "with `stickyNormal: \"stay\"`)."
        },
        Key {
            key: "notifications.timeout.critical"
            value: 0
            min: 0
            unit: "ms"
            label: "Critical"
            doc: "ms the peek of a critical notification shows; 0 (the default): until clicked or dismissed."
        },
        Key {
            key: "notifications.stickyNormal"
            value: "cap"
            oneOf: ["cap", "stay"]
            label: "Without a timeout"
            doc: "a non-critical notification without a timeout (the app's 0, or `timeout` 0): `\"cap\"` "
                + "shows it for the normal timeout (5000 if that is 0), then it waits in the history; "
                + "`\"stay\"` keeps it on the peek."
        },
        Key {
            key: "notifications.repeekOnUpdate"
            value: "summary"
            oneOf: ["summary", "always", "never"]
            label: "Peek again on update"
            doc: "an app updates a notification that already peeked: peek it again when its summary "
                + "changed (`\"summary\"`), on any change (`\"always\"`) or `\"never\"`. A change of the "
                + "progress alone never peeks again."
        },
        Key {
            key: "notifications.dedupeWindow"
            value: 3000
            min: 0
            unit: "ms"
            label: "Repeats within"
            doc: "ms in which the same app, text and urgency again is dropped (the peek showing it gets "
                + "its time again); 0: off."
        },
        Key {
            key: "notifications.stackTags"
            value: true
            label: "Stack tags"
            doc: "the same stack tag from the same app replaces the earlier one."
        },
        Key {
            key: "notifications.progress"
            value: true
            label: "Progress bar"
            doc: "a progress bar from the `value` hint."
        },
        Key {
            key: "notifications.clickOpens"
            value: [{ app: "niri", summary: "Screenshot captured", open: "clipboard" }]
            each: r => {
                for (const k of Object.keys(r)) {
                    if (!["app", "summary", "open"].includes(k))
                        return `unknown key ${k}`;
                }
                for (const k of ["app", "summary"]) {
                    if (r[k] !== undefined && (typeof r[k] !== "string" || r[k] === ""))
                        return `${k} should be a non-empty string`;
                }
                if (r.app === undefined && r.summary === undefined)
                    return "needs app or summary";
                if (typeof r.open !== "string" || r.open === "")
                    return "needs open, a state name";
                return "";
            }
            label: "Click opens"
            doc: "what a click on the peek of a notification without actions opens, as rules `{ \"app\": "
                + "…, \"summary\": …, \"open\": … }`. `app` is the app name the notification carries "
                + "(niri's own: `\"niri\"`), `summary` its title; each is compared as the whole text, any "
                + "case, and one left out matches anything (a rule needs at least one of them). The first "
                + "rule that matches opens its `open` state (a name as for `island open`); without a match "
                + "the notifications view opens, and so it does with a name that isn't a state or a state "
                + "that is off (a warning in the log). A list you set replaces the default list, so copy the default rule to keep "
                + "it; an invalid rule (an unknown key, an empty or non-text `app`/`summary`, no `open`) "
                + "makes the whole list fall back to the default, with a warning. `[]`: no rules. In the "
                + "notifications view, Enter on an entry without a default action (or a click on it once "
                + "selected) opens what its rule names, else nothing."
        },
        Key {
            key: "notifications.dnd.allowCritical"
            value: true
            label: "Critical during Do not disturb"
            doc: "critical ones still peek during Do not disturb."
        },
        Key {
            key: "notifications.dnd.duration"
            value: 0
            min: 0
            integer: true
            unit: "minutes"
            label: "Quiet for"
            doc: "minutes Do not disturb stays on after the switch in the notifications view (or IPC `dnd`) "
                + "turned it on, then it turns itself off; 0: until turned off."
        },
        Key {
            key: "notifications.dnd.steps"
            value: [60, 180]
            each: m => Number.isInteger(m) && m >= 1 ? "" : "should be a whole number of minutes, at least 1"
            label: "Time buttons"
            doc: "minutes of the buttons under Do not disturb in the notifications view (\"+1h\", \"+3h\"): "
                + "each adds its minutes to the end (from now while it is off or on until turned off); "
                + "\"−1h\" before them takes the first one's minutes off the end (only while it is on with an "
                + "end; an end at or before now turns it off); the ∞ button after them keeps it on until "
                + "turned off. `[]`: only ∞."
        },
        Key {
            key: "notifications.dnd.morning"
            value: ""
            pattern: /^(([01][0-9]|2[0-3]):[0-5][0-9])?$/
            hint: "HH:MM or empty"
            label: "Morning"
            doc: "`HH:MM`: an \"Until HH:MM\" button after the time buttons under Do not disturb in the "
                + "notifications view, on until the next such time; `\"\"`: no such button."
        },
        Key {
            key: "notifications.history.keep"
            value: "dismissed"
            oneOf: ["dismissed", "timeout"]
            label: "Keep"
            doc: "`\"dismissed\"` (an entry stays until dismissed or cleared) or `\"timeout\"` (it goes "
                + "when its peek times out, like mako; critical ones, ones without a timeout and ones that "
                + "never peeked stay)."
        },
        Key {
            key: "notifications.history.persist"
            value: true
            label: "Keep across restarts"
            doc: "keep the history across restarts (see Notifications)."
        },
        Key {
            id: historyMax

            key: "notifications.history.max"
            value: 200
            min: 1
            integer: true
            label: "Most entries"
            doc: "most entries in the history (at least 1); older entries go."
        },
        Renamed {
            key: "notifications.history.maxCount"
            to: historyMax
        },
        Key {
            key: "notifications.history.maxAgeDays"
            value: 7
            min: 0
            unit: "days"
            label: "Oldest entry"
            doc: "days an entry stays in the history (0: no limit); older entries go."
        },
        Key {
            key: "notifications.history.transient"
            value: false
            label: "Transient ones"
            doc: "keep transient notifications in the history too."
        },
        Key {
            key: "notifications.history.group"
            value: true
            label: "Group by app"
            doc: "group the history by app."
        },
        Key {
            key: "notifications.history.criticalFirst"
            value: false
            label: "Critical ones first"
            doc: "critical entries (and, grouped, the apps holding one) first in the notifications view; "
                + "`false`: newest first, critical ones too."
        },
        Key {
            key: "notifications.history.click"
            value: "select"
            oneOf: ["select", "action"]
            label: "Click on an entry"
            doc: "a click on an entry in the notifications view: `\"select\"` selects it (four lines of the body, its "
                + "actions), a click on the selected one runs its default action; `\"action\"` runs it at once "
                + "(and selects it)."
        },
        Key {
            key: "notifications.history.markOnOpen"
            value: false
            label: "Mark the selection on opening"
            doc: "the selection fill in the notifications view: `false` shows it only after a key or a click on "
                + "an entry (the entry selected on opening or by a peek click has none; the first Up or Down, "
                + "or a click on that entry, then only shows it); `true` shows it from the start, as after a key."
        }
    ]
    panels: [
        PanelSpec {
            name: "notifications"
            title: "Notifications"
            icon: "bell"
            group: "system"
            order: 10
            view: Qt.resolvedUrl("NotificationsView.qml")
        }
    ]
    peeks: [
        // A notification: { entry } (a NotificationEntry). Its source
        // (NotificationSource.qml) ranks it and takes its fullscreen
        // class by its own kind (critical, normal, low:
        // NotificationPeeks.kindOf); the rank here is one's whose
        // notification is gone.
        PeekSpec {
            kind: "notification"
            shape: "wide"
            rank: "normal"
            opens: "notifications"
            content: Qt.resolvedUrl("NotificationPeek.qml")
        },
        // The notifications waiting, collapsed into one
        // (NotificationSource): {}. Over a fullscreen window it follows the
        // notifications it stands for.
        PeekSpec {
            kind: "summary"
            shape: "wide"
            rank: "normal"
            opens: "notifications"
            content: Qt.resolvedUrl("SummaryPeek.qml")
        }
    ]
}
