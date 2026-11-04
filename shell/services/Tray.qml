pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.SystemTray

// Status notifier items (KeePassXC, Nextcloud, …).
// Each item has icon, tooltipTitle, hasMenu, menu, activate(), secondaryActivate().
Singleton {
    // qmllint disable missing-property
    readonly property list<SystemTrayItem> items: SystemTray.items.values
    // qmllint enable missing-property
}
