pragma Singleton

import QtQuick
import Quickshell

import qs.generated

// The views the island can open, in one list: IslandState takes its modes and
// what turns each on from it, the dock its icons, the IPC (`island open`,
// `island views`) its names, Settings the defaults and rules of island.states,
// dock.sections and dock.items, and IslandBody checks that each entry has a
// view. The core's views are listed here (`core`); each module's panels
// (ModuleSpec.panels, through generated/Modules.qml) join them, on with
// their module (<module>.enable).
// Imports only QtQuick, Quickshell and the generated module list: Settings
// imports this file, and the Nix build's settings check
// (nix/settings-check.nix) runs Settings with only the registry (registry/,
// generated/Modules.qml, the modules' manifests) beside it.
Singleton {
    id: root

    // The core's views. id: the name for `island open`, island.states,
    // dock.sections and dock.items; title: the name the user sees; icon: the
    // name of the Icons property the dock shows (a view's dockLive may show
    // another, e.g. a muted speaker); group: one of `groups`, or "" for a
    // view that is in no default section (a user can still put it in
    // dock.sections); order: its place in its group, lowest first; enable:
    // what turns the view on. "island.states" means it is on while that
    // setting lists its id; "" means always on; any other text is the key
    // path of a boolean setting (vpn.enable).
    // Plain JS arrays (var), not list<string>: Settings uses them as defaults,
    // and its type check wants arrays.
    readonly property var core: [
        {
            id: "launcher",
            title: "Launcher",
            icon: "layoutGrid",
            group: "find",
            order: 10,
            enable: "island.states"
        },
        {
            id: "clipboard",
            title: "Clipboard",
            icon: "clipboard",
            group: "find",
            order: 20,
            enable: "island.states"
        },
        {
            id: "network",
            title: "Network",
            icon: "wifi",
            group: "connect",
            order: 10,
            enable: "island.states"
        },
        {
            id: "vpn",
            title: "VPN",
            icon: "shield",
            group: "connect",
            order: 20,
            enable: "vpn.enable"
        },
        {
            id: "server",
            title: "Server",
            icon: "server",
            group: "connect",
            order: 30,
            enable: "server.enable"
        },
        {
            id: "sound",
            title: "Sound",
            icon: "volume2",
            group: "listen",
            order: 10,
            enable: "island.states"
        },
        {
            id: "media",
            title: "Media",
            icon: "music",
            group: "listen",
            order: 20,
            enable: "island.states"
        },
        {
            id: "wallpaper",
            title: "Wallpaper",
            icon: "image",
            group: "look",
            order: 10,
            enable: "island.states"
        },
        {
            id: "notifications",
            title: "Notifications",
            icon: "bell",
            group: "system",
            order: 10,
            enable: "island.states"
        },
        {
            id: "power",
            title: "Power",
            icon: "power",
            group: "system",
            order: 20,
            enable: "island.states"
        },
        {
            // The tray items the bar has no room for (its +n chip opens it)
            id: "tray",
            title: "Tray",
            icon: "inbox",
            group: "",
            order: 10,
            enable: ""
        }
    ]

    // The groups in the dock's default order; each is one section of the
    // dock, with a divider between them
    readonly property var groups: ["find", "connect", "listen", "look", "system"]

    // The core's views and the modules' panels, in the dock's default order:
    // by group (in the order of `groups`, group "" last), then `order`, then
    // as listed (the core first, the modules in folder order). An entry that
    // can't be one (`problems`) is left out.
    readonly property var all: built.all
    // What is wrong with a module's panel, one text each (printed once at
    // start)
    readonly property var problems: built.problems
    readonly property var built: build(Modules.all)

    // The entries from the core's views and the modules' manifests: { all,
    // problems }. A module's panel becomes { id, title, icon, group, order,
    // enable: "<module>.enable", module }. Left out: a panel whose id is
    // taken (a core view's, a mode's, an earlier panel's), whose group is
    // none of `groups` (nor ""), or without a title or an icon.
    function build(modules: var): var {
        const problems = [];
        const entries = [];
        const taken = fixed.slice();
        for (const v of core) {
            entries.push(v);
            taken.push(v.id);
        }
        for (const m of Array.from(modules)) {
            for (const p of Array.from(m.panels)) {
                const say = text => problems.push(`module ${m.name}: panel ${p.name}: ${text}; left out`);
                if (taken.includes(p.name))
                    say(`${p.name} is already a view or mode`);
                else if (p.group !== "" && !groups.includes(p.group))
                    say(`group "${p.group}" is none of ${groups.join(", ")} (nor "")`);
                else if (p.title === "")
                    say("no title");
                else if (p.icon === "")
                    say("no icon");
                else {
                    taken.push(p.name);
                    entries.push({
                        id: p.name,
                        title: p.title,
                        icon: p.icon,
                        group: p.group,
                        order: p.order,
                        enable: m.name + ".enable",
                        module: m.name
                    });
                }
            }
        }
        // Array.prototype.sort isn't stable here: the place in the list
        // breaks ties
        const rank = v => v.group === "" ? groups.length : groups.indexOf(v.group);
        const keyed = entries.map((v, i) => ({
                    v: v,
                    g: rank(v),
                    i: i
                }));
        keyed.sort((a, b) => a.g - b.g || a.v.order - b.v.order || a.i - b.i);
        return {
            all: keyed.map(k => k.v),
            problems: problems
        };
    }

    Component.onCompleted: Qt.callLater(() => {
        for (const p of root.problems)
            console.warn(`island: ${p}`);
    })

    // The dock's default sections (dock.sections, the same form): each group
    // with its views in the order of `all`
    readonly property var sections: groups.map(g => ({
                name: g,
                items: all.filter(v => v.group === g).map(v => v.id)
            }))

    // Modes that are always on and are no panel: the rest notch, a peek, the bar
    readonly property var fixed: ["rest", "peek", "bar"]
    // The panels' ids, in order
    readonly property var ids: all.map(v => v.id)
    // Every mode IslandState knows
    readonly property var modes: fixed.concat(ids)
    // The views island.states turns on
    readonly property var coreIds: all.filter(v => v.enable === "island.states").map(v => v.id)

    // The entry of a panel id, or null
    function byId(id: string): var {
        return all.find(v => v.id === id) ?? null;
    }
}
