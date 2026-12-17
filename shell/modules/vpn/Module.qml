// VPN: the state of the VPN connections the user has, their switches, kill
// switch and server lists, as a panel with a dock icon. Off by default.
// Sources: NetworkManager's VPN and WireGuard profiles (nmcli), Tailscale
// (its exit nodes), a status command of the user's (vpn.command.*).
import QtQuick

import qs.registry

ModuleSpec {
    name: "vpn"
    deps: ["coreutils", "networkmanager", "tailscale", "xdg-utils"]
    settings: [
        Key {
            key: "vpn.enable"
            value: false
            label: "VPN"
            doc: "the VPN panel and its dock icon (green while a VPN is connected). Off by default."
        },
        Key {
            key: "vpn.sources"
            value: []
            element: "string"
            each: s => ["nm", "tailscale", "command"].includes(s) ? "" : `unknown source "${s}" (one of "nm", "tailscale", "command")`
            whole: list => list.some((s, i) => list.indexOf(s) !== i) ? "names a source twice" : ""
            label: "Sources"
            doc: "the VPN sources the panel shows, in this order: `\"nm\"` (NetworkManager's VPN and "
                + "WireGuard profiles), `\"tailscale\"`, `\"command\"` (`vpn.command.*`). A source listed "
                + "shows even when it isn't there (with what is missing). `[]`: each source found, in that order: "
                + "NetworkManager when it has a VPN or WireGuard profile, Tailscale when `tailscale status` "
                + "answers (in any state), the command when `vpn.command.status` is set; one not "
                + "found is looked for again when the panel opens (at most every 30 s). A bad item makes the "
                + "whole list fall back to `[]`, with a warning."
        },
        Key {
            key: "vpn.rows"
            value: 6
            min: 1
            integer: true
            label: "List rows"
            doc: "rows a source's list shows before it scrolls."
        },
        Key {
            key: "vpn.exitNodes"
            value: "city"
            oneOf: ["city", "all", "own"]
            label: "Exit nodes"
            doc: "which Tailscale exit nodes the list shows, after \"No exit node\" and the tailnet's own "
                + "(by host name): `\"city\"` one row per city of the located ones (Mullvad's; the one in use "
                + "there, else the online one of highest priority), `\"all\"` each located node as "
                + "\"City (host)\", `\"own\"` only the tailnet's own."
        },
        Key {
            key: "vpn.command.name"
            value: "VPN"
            label: "Command source name"
            doc: "the command source's title, beside other sources."
        },
        Key {
            key: "vpn.command.status"
            value: []
            element: "string"
            label: "Status command"
            doc: "a command (a list: the program and its arguments) whose last line of output is the VPN's "
                + "state as waybar's custom-module JSON (`text`, `alt`, `class`, …), with optional "
                + "`connected` (true or false; else `class` or `alt` `\"connected\"`), `location`, `server` "
                + "(the current server's name), `servers` (`[{ \"name\": …, \"latency\": 12 }]`, latency in "
                + "ms or a text) and `killSwitch` (true or false). Run every `vpn.command.interval` seconds "
                + "under `timeout 10`. What it writes is never logged. A bad line or a failure keeps the last "
                + "good state and shows \"No status\". Arguments show in the process list (`ps`): a command "
                + "reads its own secrets, never from its arguments."
        },
        Key {
            key: "vpn.command.interval"
            value: 5
            min: 0
            integer: true
            unit: "s"
            label: "Status every"
            doc: "seconds between runs of `vpn.command.status`; 0: it runs once and keeps writing a line per "
                + "change (restarted when it ends)."
        },
        Key {
            key: "vpn.command.up"
            value: []
            element: "string"
            label: "Connect command"
            doc: "the command that connects (under `timeout 30`). An element that is exactly `{server}` "
                + "becomes the server's name as one argument (a server picked in the list; for the switch the "
                + "current or last one, left out when none is known); servers can be picked only when it has "
                + "one. The switch shows with `vpn.command.up` and `vpn.command.down` set."
        },
        Key {
            key: "vpn.command.down"
            value: []
            element: "string"
            label: "Disconnect command"
            doc: "the command that disconnects (under `timeout 30`)."
        },
        Key {
            key: "vpn.command.killSwitch"
            value: []
            element: "string"
            label: "Kill switch command"
            doc: "the command that turns the kill switch on or off; an element that is exactly `{state}` "
                + "becomes `on` or `off`. The kill switch shows only with it set and `killSwitch` in the "
                + "status."
        }
    ]
    panels: [
        PanelSpec {
            name: "vpn"
            title: "VPN"
            icon: "shield"
            group: "connect"
            order: 20
            view: Qt.resolvedUrl("VpnView.qml")
        }
    ]
}
