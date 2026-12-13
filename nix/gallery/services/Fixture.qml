pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Gallery only (nix/gallery.nix): the data the fixture services show. The
// default world is gallery/world.json; a scenario's `world` is merged over
// it (objects merge key by key, anything else replaces), and the services
// bind to `world`, so a new scenario is one assignment. Strings starting
// with "@/" are paths in the gallery folder (the generated images).
Singleton {
    id: root

    readonly property string dir: Quickshell.shellPath("gallery")
    readonly property var base: parse(worldFile.text())
    property var world: resolve(base)

    // Desktop entries for the real Apps (its `applications`), shaped like
    // Quickshell's DesktopEntry
    readonly property var apps: (world.apps ?? []).map(a => ({
                id: a.id,
                name: a.name,
                genericName: a.generic ?? "",
                icon: a.icon ?? "",
                comment: a.comment ?? "",
                command: a.command ?? [],
                keywords: a.keywords ?? [],
                categories: a.categories ?? [],
                actions: (a.actions ?? []).map(x => ({
                            name: x.name,
                            icon: x.icon ?? "",
                            command: x.command ?? []
                        }))
            }))

    function parse(text: string): var {
        try {
            return JSON.parse(text);
        } catch (e) {
            console.error(`gallery: ${worldFile.path} is not valid JSON (${e.message})`);
            return {};
        }
    }

    // A scenario's overrides over the default world
    function apply(overrides: var): void {
        world = resolve(merge(base, overrides ?? {}));
    }

    function isObject(v: var): bool {
        return v !== null && typeof v === "object" && !Array.isArray(v);
    }

    function merge(a: var, b: var): var {
        if (!isObject(a) || !isObject(b))
            return b;
        const out = Object.assign({}, a);
        for (const k of Object.keys(b))
            out[k] = k in a ? merge(a[k], b[k]) : b[k];
        return out;
    }

    function resolve(v: var): var {
        if (typeof v === "string")
            return v.startsWith("@/") ? dir + "/" + v.substring(2) : v;
        if (Array.isArray(v))
            return v.map(x => resolve(x));
        if (isObject(v)) {
            const out = {};
            for (const k of Object.keys(v))
                out[k] = resolve(v[k]);
            return out;
        }
        return v;
    }

    // The fixed "now" of the world: every clock, age and "until" follows it
    readonly property date now: new Date(world.clock?.now ?? "2026-12-11T09:41:00")

    FileView {
        id: worldFile

        path: root.dir + "/world.json"
        blockLoading: true
    }
}
