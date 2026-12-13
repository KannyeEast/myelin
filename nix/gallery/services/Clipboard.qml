pragma Singleton

import QtQuick
import Quickshell

import "Clip.js" as Clip

// Gallery fixture for services/Clipboard.qml: the world's history and
// pinned lists as cliphist lists them (one preview per line; an image is
// "[[ binary data 12 KiB png 800x600 ]]"), parsed and searched by the real
// rules (Clip.js), with generated thumbnails; nothing is copied or pasted.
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
            if (e.kind === "image" && thumbs[e.preview])
                out[e.key] = thumbs[e.preview];
        }
        return out;
    }

    property bool viewing: false
    property bool islandFocused: false

    function search(query: string): var {
        return Clip.search(entries, pinned, query);
    }

    // The previews as cliphist lists them, ids counted down from `firstId`
    // (the newest, highest id, first), through the real parse
    function parse(previews: var, db: string, firstId: int): var {
        return Clip.parse(previews.map((preview, i) => `${firstId + previews.length - i}\t${preview}`).join("\n"), db, []);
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
