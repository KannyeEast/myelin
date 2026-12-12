pragma Singleton

import QtQuick
import Quickshell

// Gallery fixture for services/Tray.qml: the world's tray, plain objects
// { id, title, icon, tooltipTitle, tooltipDescription } (TrayItem takes var
// in the gallery copy).
Singleton {
    id: root

    readonly property var items: (Fixture.world.tray ?? []).map(t => ({
                id: t.id,
                title: t.title,
                tooltipTitle: t.tooltipTitle ?? "",
                tooltipDescription: t.tooltipDescription ?? "",
                icon: "file://" + t.icon,
                onlyMenu: false,
                hasMenu: false,
                menu: null
            }))

    // Same filter as the real one (tray.hide)
    readonly property var shown: visibleOf(items, Settings.tray.hide)

    function visibleOf(all: var, hide: var): var {
        if (hide.length === 0)
            return Array.from(all);
        const names = hide.map(n => n.toLowerCase());
        return Array.from(all).filter(i => !names.includes(i.id.toLowerCase()) && !names.includes(i.title.toLowerCase()));
    }

    function list(): string {
        return Array.from(items).map(i => i.id + "\t" + i.title).join("\n");
    }
}
