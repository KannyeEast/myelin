pragma Singleton

import QtQuick
import Quickshell

import qs.services

import "VpnModel.js" as VpnModel

// Gallery fixture for modules/vpn/Vpn.qml: the world's vpn (Fixture, in
// qs.services), `sources` as Vpn.qml makes them; a field left out takes
// the value below. Actions do nothing.
Singleton {
    readonly property var data: Fixture.world.vpn ?? {}
    property bool viewing: false

    readonly property var sources: (data.sources ?? []).map(s => Object.assign({
                kind: "command",
                title: "VPN",
                status: "ready",
                note: "",
                noteBad: false,
                hint: "",
                connected: false,
                connecting: false,
                busy: false,
                canToggle: true,
                canPick: true,
                rowButtons: false,
                subtitle: "",
                listTitle: "Servers",
                emptyText: "",
                killSwitch: null,
                canLogin: false,
                loginText: ""
            }, s, {
                rows: (s.rows ?? []).map(r => Object.assign({
                            id: r.name,
                            detail: "",
                            current: false,
                            connecting: false,
                            offline: false,
                            error: false,
                            asks: [],
                            wrong: false
                        }, r))
            }))
    readonly property bool connected: VpnModel.connected(sources)
    readonly property bool connecting: VpnModel.connecting(sources)
    readonly property string title: VpnModel.title(sources)
    readonly property string subtitle: VpnModel.subtitle(sources)
    readonly property string findable: VpnModel.findable

    function source(kind: string): var {
        return sources.find(s => s.kind === kind) ?? null;
    }

    function row(kind: string, id: string): var {
        return VpnModel.row(sources, kind, id);
    }

    function toggle(kind: string, on: bool): void {
    }

    function pick(kind: string, id: string): void {
    }

    function drop(kind: string, id: string): void {
    }

    function answer(kind: string, id: string, values: var): void {
    }

    function cancelAsk(kind: string): void {
    }

    function cancelAsks(): void {
    }

    function setKillSwitch(kind: string, on: bool): void {
    }

    function login(kind: string): void {
    }

    function refresh(): void {
    }
}
