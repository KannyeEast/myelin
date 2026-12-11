pragma Singleton

import QtQuick
import Quickshell

// Gallery fixture for services/Clipboard.qml: the world's history and
// pinned lists as cliphist lists them (one preview per line; an image is
// "[[ binary data 12 KiB png 800x600 ]]"), parsed by the real rules, with
// generated thumbnails; nothing is copied or pasted.
//
// world.clipboard: { history: [preview], pinned: [preview], thumbnails: {
// <preview>: <image> } }
Singleton {
    id: root

    readonly property var data: Fixture.world.clipboard ?? {}

    readonly property var entries: parse(data.history ?? [], "history", 1000)
    readonly property var pinned: parse(data.pinned ?? [], "pinned", 1)
    readonly property bool loaded: true
    readonly property bool ready: true
    readonly property bool watching: Settings.clipboard.watch
    readonly property var thumbnails: {
        const out = {};
        const thumbs = data.thumbnails ?? {};
        for (const e of entries.concat(pinned)) {
            if (e.image && thumbs[e.preview])
                out[e.key] = thumbs[e.preview];
        }
        return out;
    }

    property bool viewing: false
    property bool islandFocused: false

    // Same as the real one
    function search(query: string): var {
        const words = query.toLowerCase().split(/\s+/).filter(w => w !== "");
        const match = e => words.every(w => e.lower.includes(w));
        const pinnedTexts = new Set(pinned.filter(p => !p.image && !p.preview.endsWith("…")).map(p => p.preview));
        return pinned.filter(match).concat(entries.filter(e => match(e) && !(!e.image && pinnedTexts.has(e.preview))));
    }

    // The real parse, over previews with ids counted down from `firstId`
    // (cliphist lists the newest, highest id, first)
    function parse(previews: var, db: string, firstId: int): var {
        return previews.map((preview, i) => {
            const id = String(firstId + previews.length - i);
            const m = /^\[\[ binary data ([0-9]+ (?:B|KiB|MiB)) ([a-z]+) ([0-9]+)x([0-9]+) \]\]$/.exec(preview);
            const text = m ? `${m[2]} ${m[3]}×${m[4]} · ${m[1]}` : preview;
            return {
                key: db + "-" + id,
                id: id,
                db: db,
                preview: preview,
                text: text,
                lower: text.toLowerCase(),
                image: m !== null,
                fmt: m ? m[2] : "",
                w: m ? Number(m[3]) : 0,
                h: m ? Number(m[4]) : 0,
                size: m ? m[1] : ""
            };
        });
    }

    function pick(entry: var, paste: bool): void {
    }

    function pin(entry: var): void {
    }

    function unpin(entry: var): void {
    }

    function remove(entry: var): void {
    }

    function clearHistory(): void {
    }

    function copyText(text: string): void {
    }

    function requestThumbnail(entry: var): void {
    }
}
