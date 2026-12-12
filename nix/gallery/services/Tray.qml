pragma Singleton

import QtQuick
import Quickshell

// Gallery fixture for services/Tray.qml: the world's tray, plain objects
// { id, title, icon, status ("passive", "active" or "attention"),
// tooltipTitle, tooltipDescription, hasMenu, onlyMenu } (TrayItem takes var
// in the gallery copy; a menu itself is never there). activate(),
// secondaryActivate() and scroll() only add to `calls`, for tests.
Singleton {
    id: root

    // What the items were asked to do, in order: { id, call, args }
    property var calls: []

    function record(id: string, call: string, args: var): void {
        calls = calls.concat([
            {
                id: id,
                call: call,
                args: args
            }
        ]);
    }

    readonly property var items: (Fixture.world.tray ?? []).map(t => ({
                id: t.id,
                title: t.title,
                status: t.status ?? "active",
                tooltipTitle: t.tooltipTitle ?? "",
                tooltipDescription: t.tooltipDescription ?? "",
                icon: "file://" + t.icon,
                onlyMenu: t.onlyMenu ?? false,
                hasMenu: t.hasMenu ?? false,
                menu: null,
                activate: () => root.record(t.id, "activate", []),
                secondaryActivate: () => root.record(t.id, "secondaryActivate", []),
                scroll: (delta, horizontal) => root.record(t.id, "scroll", [delta, horizontal])
            }))

    // Same filter as the real one (tray.hide)
    readonly property var shown: visibleOf(items, Settings.tray.hide)

    // Same as the real one: BarView sets it
    property int barCount: 0

    function visibleOf(all: var, hide: var): var {
        if (hide.length === 0)
            return Array.from(all);
        const names = hide.map(n => n.toLowerCase());
        return Array.from(all).filter(i => !names.includes(i.id.toLowerCase()) && !names.includes(i.title.toLowerCase()));
    }

    function needsAttention(item: var): bool {
        return item.status === "attention";
    }

    // The same text rules as the real one
    function firstLine(text: string): string {
        const plain = text.replace(/<br\s*\/?>|<\/p>|<\/div>/gi, "\n").replace(/<[^>]*>/g, "").replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, "\"").replace(/&#39;|&apos;/g, "'").replace(/&nbsp;/g, " ").replace(/&amp;/g, "&");
        return plain.split("\n").map(line => line.trim()).find(line => line !== "") ?? "";
    }

    function nameOf(item: var): string {
        return item.title || firstLine(item.tooltipTitle) || item.id;
    }

    function detailOf(item: var): string {
        const line = firstLine(item.tooltipDescription);
        if (line !== "")
            return line;
        const titleLine = firstLine(item.tooltipTitle);
        return titleLine !== nameOf(item) ? titleLine : "";
    }

    function list(): string {
        return Array.from(items).map(i => i.id + "\t" + i.title).join("\n");
    }
}
