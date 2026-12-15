pragma Singleton

import QtQuick
import Quickshell

import qs.services

// Gallery fixture for modules/network/Bluez.qml: the world's adapter,
// devices and pairing request (Fixture, in qs.services) as plain objects (no
// BlueZ, no agent); nothing pairs.
//
// world.bluetooth: { available, enabled, blocked, searching, visible,
// devices: [{ name, icon (BlueZ's, e.g. "input-mouse"; absent: none),
// connected, paired, battery (0..1, absent: none), state ("", "connecting",
// "disconnecting"), pairing }], request: { kind ("",
// "confirm", "displayPasskey", "displayPin", "passkey", "pin", "authorize",
// "service"), name, code, entered, uuid (a service's) } }
Singleton {
    id: root

    readonly property var data: Fixture.world.bluetooth ?? {}
    readonly property var request: data.request ?? {}

    readonly property bool available: data.available ?? true
    readonly property bool blocked: data.blocked ?? false
    readonly property bool enabled: available && (data.enabled ?? true)
    readonly property bool searching: data.searching ?? false

    // Sorted like the real one: connected, paired, then by name
    readonly property var devices: (data.devices ?? []).map(d => ({
                name: d.name,
                icon: d.icon ?? "",
                connected: d.connected ?? false,
                paired: d.paired ?? false,
                batteryAvailable: d.battery !== undefined,
                battery: d.battery ?? 0,
                state: d.state ?? "",
                pairing: d.pairing ?? false
            })).sort((a, b) => (b.connected - a.connected) || (b.paired - a.paired) || a.name.localeCompare(b.name))
    readonly property bool visible: data.visible ?? false
    readonly property bool agentActive: true

    readonly property string requestKind: request.kind ?? ""
    readonly property string requestName: request.name ?? ""
    readonly property string requestCode: request.code ?? ""
    readonly property int requestEntered: request.entered ?? 0
    readonly property string requestUuid: request.uuid ?? ""

    function setEnabled(on: bool): void {
    }

    function search(): void {
    }

    function setVisible(on: bool): void {
    }

    // The device named in the request is the one pairing (the real one
    // matches its D-Bus path)
    function isPairing(d: var): bool {
        return d.pairing || requestKind !== "" && requestKind !== "service" && requestName === d.name;
    }

    // Same as the real ones: pairing, connecting or disconnecting
    function busy(d: var): bool {
        return isPairing(d) || d.state === "connecting" || d.state === "disconnecting";
    }

    function stateText(d: var): string {
        if (isPairing(d))
            return "Pairing…";
        if (d.state === "connecting")
            return "Connecting…";
        if (d.state === "disconnecting")
            return "Disconnecting…";
        if (d.connected)
            return "Connected";
        return d.paired ? "Paired" : "";
    }

    function toggle(d: var): void {
    }

    function cancelPairing(d: var): void {
    }

    function forget(d: var): void {
    }

    function accept(): void {
    }

    function reject(): void {
    }

    function submit(text: string): void {
    }
}
