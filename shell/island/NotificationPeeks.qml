pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Notifications

import qs.services

// What the notifications' peeks read of the queue (Notifications.queue):
// a notification's kind and the ones a summary peek stands for. Values and
// functions only, nothing that acts on a change: the summary peek's content
// (SummaryPeek) and the notifications' peek source (NotificationSource)
// read them.
Singleton {
    // The notifications a summary peek stands for: the non-critical ones
    // waiting that may peek now (not low ones over a fullscreen window)
    readonly property list<NotificationEntry> collapsible: Notifications.queue.filter(e => !e.critical && Peeks.allowed(kindOf(e)))
    // ... and the newest of them (null without any)
    readonly property NotificationEntry newest: collapsible.reduce((a, e) => a === null || e.time > a.time ? e : a, null)

    // A notification's kind: critical, normal or low (a rank of
    // Peeks.priorities and a class of Peeks.fullscreenKinds)
    function kindOf(e: NotificationEntry): string {
        return e.critical ? "critical" : e.urgency === NotificationUrgency.Low ? "low" : "normal";
    }
}
