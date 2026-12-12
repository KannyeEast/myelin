pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.SystemTray

// Status notifier items (KeePassXC, Nextcloud, …).
// Each item has icon, title, status, tooltipTitle, tooltipDescription,
// hasMenu, onlyMenu, menu, activate(), secondaryActivate(), scroll(). The
// widgets and views take items as they come and ask this file about them
// (needsAttention, nameOf, detailOf), so they need no SystemTray import (the
// gallery's fixture replaces this file).
Singleton {
    id: root

    // qmllint disable missing-property
    readonly property list<SystemTrayItem> items: SystemTray.items.values
    // qmllint enable missing-property

    // The items the bar shows: all but those tray.hide names
    readonly property var shown: visibleOf(items, Settings.tray.hide)

    // How many of `shown`, from the first, the bar draws (BarView sets it from
    // its room and bar.tray.max); the tray list (TrayView) shows the rest.
    // 0 while the bar has no tray part: the list then shows them all.
    property int barCount: 0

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

    // The item asks for attention (SNI status NeedsAttention)
    function needsAttention(item: var): bool {
        return item.status === Status.NeedsAttention;
    }

    // A tooltip text as plain text, its first line only (the tooltip's
    // description may hold a little HTML)
    function firstLine(text: string): string {
        const plain = text.replace(/<br\s*\/?>|<\/p>|<\/div>/gi, "\n").replace(/<[^>]*>/g, "").replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, "\"").replace(/&#39;|&apos;/g, "'").replace(/&nbsp;/g, " ").replace(/&amp;/g, "&");
        return plain.split("\n").map(line => line.trim()).find(line => line !== "") ?? "";
    }

    // The app's name: its title, else its tooltip's title, else its id
    function nameOf(item: var): string {
        return item.title || firstLine(item.tooltipTitle) || item.id;
    }

    // The item's tooltip description; without one, a tooltip title that
    // says more than the app's name
    function detailOf(item: var): string {
        const line = firstLine(item.tooltipDescription);
        if (line !== "")
            return line;
        const titleLine = firstLine(item.tooltipTitle);
        return titleLine !== nameOf(item) ? titleLine : "";
    }

    // One line per item, "id<TAB>title", for tray.hide
    function list(): string {
        return Array.from(items).map(i => i.id + "\t" + i.title).join("\n");
    }
}
