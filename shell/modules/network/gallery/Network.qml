pragma Singleton

import QtQuick
import Quickshell

import qs.services

// Gallery fixture for modules/network/Network.qml: the world's Wi-Fi, wired
// and join state (Fixture, in qs.services) as plain objects; the logic the
// view reads (state texts, password and join rules) is the real one's, with
// the security as a word. Nothing connects.
//
// world.network: { wifi (a Wi-Fi device), enabled, hardware, wired: null |
// { link, connected, speed (Mb/s) }, online, limited, nmcli, failed (name of the last
// failed network), joinBusy, joinName, joinError, details (the connected
// network's: { address, frequency, channel, rate }, none without nmcli),
// networks: [{ name, signal (0..1), security ("open", "owe", "wpa", "wpa2",
// "sae", "eap", "wep"), known, connected, state ("", "connecting",
// "disconnecting") }] }
Singleton {
    id: root

    readonly property var data: Fixture.world.network ?? {}

    readonly property bool available: true
    readonly property var wifiDevice: (data.wifi ?? true) ? {
        name: "wlan0"
    } : null
    readonly property bool wifiEnabled: data.enabled ?? true
    readonly property bool wifiHardwareEnabled: data.hardware ?? true

    property bool scanWanted: false

    readonly property var networks: sortNetworks((data.networks ?? []).map(n => ({
                    name: n.name,
                    signalStrength: n.signal ?? 0.5,
                    security: n.security ?? "wpa2",
                    known: n.known ?? false,
                    connected: n.connected ?? false,
                    state: n.state ?? "",
                    stateChanging: (n.state ?? "") !== ""
                })))
    readonly property var activeWifi: networks.find(n => n.connected) ?? null
    readonly property string activeName: activeWifi ? activeWifi.name : ""

    readonly property string failedName: data.failed ?? ""
    readonly property bool nmcliAvailable: data.nmcli ?? true
    readonly property bool joinBusy: data.joinBusy ?? false
    readonly property string joinName: data.joinName ?? ""
    readonly property string joinError: data.joinError ?? ""
    readonly property bool canJoin: nmcliAvailable && !joinBusy

    // Same as the real one
    readonly property var phase2Methods: ({
            peap: ["mschapv2", "gtc"],
            ttls: ["pap", "mschapv2", "mschap", "chap"]
        })

    signal joinFinished(bool ok)

    readonly property var details: nmcliAvailable ? data.details ?? {} : {}

    readonly property bool hasWired: (data.wired ?? null) !== null
    readonly property bool wiredLink: hasWired && (data.wired.link ?? false)
    readonly property bool wiredConnected: hasWired && (data.wired.connected ?? false) && wiredLink
    readonly property int wiredSpeed: hasWired ? data.wired.speed ?? 0 : 0
    readonly property bool online: data.online ?? true
    readonly property bool limited: data.limited ?? false

    function signalBars(n: var): int {
        return Math.min(4, 1 + Math.floor(n.signalStrength * 4));
    }

    function sortNetworks(list: var): var {
        return list.sort((a, b) => (b.connected - a.connected) || (b.known - a.known) || (signalBars(b) - signalBars(a)) || a.name.localeCompare(b.name));
    }

    function setWifi(enabled: bool): void {
    }

    function secured(n: var): bool {
        return n.security !== "open" && n.security !== "owe";
    }

    function takesKey(n: var): bool {
        return n.security === "wpa" || n.security === "wpa2" || n.security === "sae";
    }

    function enterprise(n: var): bool {
        return n.security === "eap";
    }

    function joinable(n: var): bool {
        return !n.known && enterprise(n) && nmcliAvailable;
    }

    function joining(n: var): bool {
        return joinBusy && n.name === joinName;
    }

    function supported(n: var): bool {
        return n.known || n.security === "open" || n.security === "owe" || takesKey(n) || joinable(n);
    }

    function asksPassword(n: var): bool {
        return takesKey(n) && (!n.known || failedName === n.name);
    }

    function keyValid(n: var, key: string): bool {
        return key !== "" && keyHint(n, key) === "";
    }

    function keyHint(n: var, key: string): string {
        return n.security === "sae" ? "" : pskHint(key);
    }

    // Same as the real one
    function pskHint(key: string): string {
        const bytes = byteLength(key);
        if (bytes === 0 || bytes >= 8 && bytes <= 63 || /^[0-9a-fA-F]{64}$/.test(key))
            return "";
        return bytes < 8 ? "At least 8 characters" : "At most 63 characters";
    }

    function byteLength(text: string): int {
        return encodeURIComponent(text).replace(/%[0-9A-F]{2}/g, "x").length;
    }

    function failed(n: var): bool {
        return failedName === n.name && !joining(n) && !n.connected && !n.stateChanging;
    }

    function stateText(n: var): string {
        if (joining(n))
            return "Joining…";
        if (n.connected)
            return "Connected";
        if (n.state === "connecting")
            return "Connecting…";
        if (n.state === "disconnecting")
            return "Disconnecting…";
        if (failed(n))
            return takesKey(n) ? "Wrong password?" : "Failed";
        if (n.known)
            return "Saved";
        if (enterprise(n))
            return nmcliAvailable ? "Enterprise" : "Needs nmcli for 802.1X";
        if (n.security === "wep")
            return "WEP · unsupported";
        return supported(n) ? "" : "Unsupported";
    }

    function securityText(n: var): string {
        return ({
                sae: "WPA3",
                wpa2: "WPA2",
                wpa: "WPA",
                eap: "802.1X",
                wep: "WEP",
                owe: "OWE"
            })[n.security] ?? "Open";
    }

    function networkByName(name: string): var {
        return networks.find(n => n.name === name) ?? null;
    }

    function connect(n: var): void {
    }

    function connectWithPassword(n: var, key: string): void {
    }

    function disconnect(n: var): void {
    }

    function forget(n: var): void {
    }

    // Same as the real ones
    function joinMissing(o: var): bool {
        return o.ssid === "" || o.security === "psk" && o.password === "" || o.security === "eap" && (o.identity === "" || o.password === "" || o.ca === "file" && o.caPath === "");
    }

    function joinProblem(o: var): string {
        if (byteLength(o.ssid) > 32)
            return "SSID over 32 bytes";
        if (networks.some(n => n.known && n.name === o.ssid))
            return "Saved already: pick it in the list";
        if (o.security === "psk" && pskHint(o.password) !== "")
            return pskHint(o.password);
        if (o.security === "eap") {
            if (!(phase2Methods[o.eap] ?? []).includes(o.phase2))
                return "Inner authentication missing";
            if (o.ca === "file" && o.caPath !== "" && !o.caPath.startsWith("/") && !o.caPath.startsWith("~/"))
                return "Certificate: absolute path";
        }
        return "";
    }

    function readDetails(): void {
    }

    function join(o: var): bool {
        return false;
    }

    function cancelJoin(): void {
    }
}
