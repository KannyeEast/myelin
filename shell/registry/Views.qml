pragma Singleton

import QtQuick
import Quickshell

// The views the island can open, in one list: IslandState takes its modes and
// what turns each on from it, the dock its icons, the IPC (`island open`,
// `island views`) its names, Settings the defaults and rules of island.states,
// dock.sections and dock.items, and IslandBody checks that each entry has a view.
// Imports only QtQuick and Quickshell: Settings imports this file, and the
// Nix build's settings check (nix/settings-check.nix) runs Settings with only
// the registry (registry/, generated/, the modules' manifests) beside it.
Singleton {
    id: root

    // In the dock's default order (`sections`), grouped. id: the name for
    // `island open`, island.states, dock.sections and dock.items; title: the
    // name the user sees; icon: the name of the Icons property the dock shows
    // (Dock swaps in another for some states, e.g. a muted speaker); group:
    // one of `groups`, or "" for a view that is in no default section (a
    // user can still put it in dock.sections); enable: what turns the view
    // on. "island.states" means it is on while that setting lists its id; ""
    // means always on; any other text is the key path of a boolean setting
    // (vpn.enable).
    // Plain JS arrays (var), not list<string>: Settings uses them as defaults,
    // and its type check wants arrays.
    readonly property var all: [
        {
            id: "launcher",
            title: "Launcher",
            icon: "layoutGrid",
            group: "find",
            enable: "island.states"
        },
        {
            id: "clipboard",
            title: "Clipboard",
            icon: "clipboard",
            group: "find",
            enable: "island.states"
        },
        {
            id: "network",
            title: "Network",
            icon: "wifi",
            group: "connect",
            enable: "island.states"
        },
        {
            id: "vpn",
            title: "VPN",
            icon: "shield",
            group: "connect",
            enable: "vpn.enable"
        },
        {
            id: "server",
            title: "Server",
            icon: "server",
            group: "connect",
            enable: "server.enable"
        },
        {
            id: "sound",
            title: "Sound",
            icon: "volume2",
            group: "listen",
            enable: "island.states"
        },
        {
            id: "media",
            title: "Media",
            icon: "music",
            group: "listen",
            enable: "island.states"
        },
        {
            id: "wallpaper",
            title: "Wallpaper",
            icon: "image",
            group: "look",
            enable: "island.states"
        },
        {
            id: "notifications",
            title: "Notifications",
            icon: "bell",
            group: "system",
            enable: "island.states"
        },
        {
            id: "power",
            title: "Power",
            icon: "power",
            group: "system",
            enable: "island.states"
        },
        {
            // The tray items the bar has no room for (its +n chip opens it)
            id: "tray",
            title: "Tray",
            icon: "inbox",
            group: "",
            enable: ""
        }
    ]

    // The groups in the dock's default order; each is one section of the
    // dock, with a divider between them
    readonly property var groups: ["find", "connect", "listen", "look", "system"]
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
