pragma Singleton

import QtQuick
import Quickshell

import qs.services

import "VpnModel.js" as VpnModel

// The VPN panel's state: one source per backend (VpnNm, VpnCommand), in
// the order of vpn.sources, or, with it empty, each one found. A source is
// a plain object (a backend's `source`): kind, title, status, note, hint,
// connected, connecting, busy, canToggle, canPick, rowButtons, subtitle,
// listTitle, rows (id, name, detail, current, connecting, offline, error,
// asks, wrong), emptyText, killSwitch (null: no switch), canLogin and
// loginText. The view reads rows through row(kind, id), so a list keyed by
// ids keeps its rows while they change. A backend not shown looks for itself
// when the panel opens (at most every 30 s), never on a timer. Nothing runs
// while the module is off (`live`). Typed secrets go straight through
// answer() to the backend's command; none is kept here.
Singleton {
    id: root

    readonly property bool live: Settings.moduleOn("vpn")
    // The panel shows (VpnView binds it)
    property bool viewing: false
    readonly property var listed: Settings.valueAt("vpn.sources") ?? []
    readonly property bool auto: listed.length === 0

    // Every backend, in the order sources show without vpn.sources
    readonly property var backends: [nm, command]
    readonly property var sources: {
        const order = auto ? backends : listed.map(k => backends.find(b => b.kind === k)).filter(b => b !== undefined);
        return order.filter(b => b.shown).map(b => b.source);
    }
    readonly property bool connected: VpnModel.connected(sources)
    readonly property bool connecting: VpnModel.connecting(sources)
    readonly property string title: VpnModel.title(sources)
    readonly property string subtitle: VpnModel.subtitle(sources)
    // What the panel finds with vpn.sources empty
    readonly property string findable: VpnModel.findable

    function backend(kind: string): var {
        return backends.find(b => b.kind === kind) ?? null;
    }

    function source(kind: string): var {
        return sources.find(s => s.kind === kind) ?? null;
    }

    function row(kind: string, id: string): var {
        return VpnModel.row(sources, kind, id);
    }

    function toggle(kind: string, on: bool): void {
        backend(kind)?.toggle(on);
    }

    function pick(kind: string, id: string): void {
        backend(kind)?.pick(id);
    }

    function drop(kind: string, id: string): void {
        backend(kind)?.drop(id);
    }

    // The values typed for a row's asks ({ <entry id>: text }), used once
    function answer(kind: string, id: string, values: var): void {
        backend(kind)?.answer(id, values);
    }

    function cancelAsk(kind: string): void {
        backend(kind)?.cancelAsk();
    }

    // Every open ask (the panel closed)
    function cancelAsks(): void {
        for (const b of backends) {
            if (typeof b.cancelAsk === "function")
                b.cancelAsk();
        }
    }

    function setKillSwitch(kind: string, on: bool): void {
        backend(kind)?.setKillSwitch(on);
    }

    // A source's login (one with canLogin)
    function login(kind: string): void {
        const b = backend(kind);
        if (b !== null && typeof b.login === "function")
            b.login();
    }

    function refresh(): void {
        for (const b of backends)
            b.refresh();
    }

    onViewingChanged: if (viewing)
        refresh()

    VpnNm {
        id: nm

        live: root.live
        viewing: root.viewing
        listed: root.listed.includes(kind)
        auto: root.auto
    }

    VpnCommand {
        id: command

        live: root.live
        listed: root.listed.includes(kind)
        auto: root.auto
    }
}
