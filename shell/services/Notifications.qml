pragma Singleton

import QtQuick
import Quickshell

// Mock: sample data, touches nothing on the system. A real backend replaces this
// file and keeps the interface.
Singleton {
    // A new notification arrived; the island peeks it. The mock never sends it,
    // the real server will.
    signal posted(summary: string)

    property var items: [
        { id: 1, app: "Mail", summary: "Quarterly report attached", time: "2m", color: "#5f93c4" },
        { id: 2, app: "Nextcloud", summary: "3 files synced", time: "12m", color: "#58a875" },
        { id: 3, app: "KeePassXC", summary: "Database locked", time: "1h", color: "#8f8378" }
    ]

    function dismiss(id: int): void {
        items = items.filter(n => n.id !== id);
    }
}
