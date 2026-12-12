pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.SystemTray

// Status notifier items (KeePassXC, Nextcloud, …).
// Each item has icon, title, tooltipTitle, tooltipDescription, hasMenu, menu,
// activate(), secondaryActivate().
Singleton {
    id: root

    // qmllint disable missing-property
    readonly property list<SystemTrayItem> items: SystemTray.items.values
    // qmllint enable missing-property

    // The items the bar shows: all but those tray.hide names
    readonly property var shown: visibleOf(items, Settings.tray.hide)

    // An item's id or title (any case) is in `hide`. Takes var: the typed
    // list has no JS array methods for the linter.
    function visibleOf(all: var, hide: var): var {
        // Nothing hidden: don't read the titles (a title change would
        // rebuild every icon and close an open tray menu)
        if (hide.length === 0)
            return Array.from(all);
        const names = hide.map(n => n.toLowerCase());
        return Array.from(all).filter(i => !names.includes(i.id.toLowerCase()) && !names.includes(i.title.toLowerCase()));
    }

    // One line per item, "id<TAB>title", for tray.hide
    function list(): string {
        return Array.from(items).map(i => i.id + "\t" + i.title).join("\n");
    }
}
