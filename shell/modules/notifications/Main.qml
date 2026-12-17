// The notifications module's runtime, while it is on: the notifications'
// peek source, the shell's own notifications (a launch that failed, Bus's
// notifications provider) and the `notifications` IPC target. The server
// itself is Notifications' (gated on the module there: the singleton
// outlives this Scope).
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

import qs.island
import qs.services

Scope {
    // The notifications waiting peek through their source
    NotificationSource {}

    // An app or a command started from the launcher ended with an error
    // within its first seconds: a low notification says so ("Blender ·
    // couldn't start", "htop -d 5 · exited 1"); for a command typed with a
    // leading space ("Command · exited 1") only a peek, kept nowhere
    Connections {
        target: Launch

        function onFailed(name: string, icon: string, code: int, kind: string, keep: bool): void {
            Notifications.post({
                appName: name,
                icon: icon,
                summary: kind === "app" ? "couldn't start" : `exited ${code}`,
                urgency: NotificationUrgency.Low,
                transient: !keep
            });
        }
    }

    // Gives Bus the notifications: what posts through Bus.notify (a Wi-Fi
    // join that failed, a low battery) lands in Notifications
    NotifySink {
        id: notifySink

        function post(d: var): void {
            Notifications.post(d);
        }

        Component.onCompleted: Bus.notifications = notifySink
    }

    // myelin ipc call notifications dismissLatest
    // "Latest": the one on the peek, else the newest in the history.
    IpcHandler {
        target: "notifications"

        function dismissLatest(): void {
            Notifications.dismiss(Notifications.latest());
        }
        // Its default action, else its first
        function invokeLatest(): void {
            const e = Notifications.latest();
            if (Notifications.invoke(e, "") && IslandState.mode === "peek" && IslandState.peekData.entry === e)
                IslandState.closeWith("clicked");
        }
        function clear(): void {
            Notifications.clear();
        }
        function open(): void {
            Focus.open("notifications");
        }
        // Do not disturb: toggle (like the view's switch: on for
        // notifications.dnd.duration, 0 = until turned off), on for
        // `minutes` (0 = until turned off), off, and the state as text
        function dnd(): void {
            Notifications.toggleDnd();
        }
        function dndOn(minutes: int): void {
            Notifications.setDnd(true, Math.max(0, minutes));
        }
        function dndOff(): void {
            Notifications.setDnd(false, 0);
        }
        function dndStatus(): string {
            if (!Notifications.dnd)
                return "off";
            return Notifications.dndUntil > 0 ? "on until " + Qt.formatDateTime(new Date(Notifications.dndUntil), "yyyy-MM-dd HH:mm") : "on";
        }
    }
}
