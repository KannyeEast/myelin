pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Networking

// NetworkManager through Quickshell.Networking: wired state, Wi-Fi on/off,
// scan, connect to saved, open and WPA/WPA2/WPA3-Personal networks (the key is
// saved with the new profile), disconnect, forget. Not here yet (part 2, via
// nmcli): new WPA-Enterprise (802.1X) profiles and hidden SSIDs; saved ones of
// either connect normally. No secret agent: a prompt NetworkManager raises
// later (key changed) shows up as a failed connect, and the view asks again.
//
// Quickshell.Networking's enums stay in this file; views get bools and
// strings. It also exports a type named Network, which views would get instead
// of this singleton if they imported it.
Singleton {
    id: root

    readonly property bool available: Networking.backend !== NetworkBackendType.None

    // Quickshell 0.3.2's Networking type info declares its models opaque, so
    // the linter can't see `values`; it works at runtime.
    // qmllint disable missing-property
    readonly property var allDevices: Networking.devices.values
    readonly property var wifiNetworks: wifiDevice ? wifiDevice.networks.values : []
    // qmllint enable missing-property

    readonly property WifiDevice wifiDevice: pickDevice(DeviceType.Wifi)
    readonly property WiredDevice wiredDevice: pickDevice(DeviceType.Wired)

    // Wi-Fi
    readonly property bool wifiEnabled: Networking.wifiEnabled
    readonly property bool wifiHardwareEnabled: Networking.wifiHardwareEnabled
    // Set by the view while its Wi-Fi list is on screen. Scanning without it
    // shows only saved and active networks.
    property bool scanWanted: false
    // Sorted by keys that rarely change (connected, saved, signal in 4 steps,
    // name), so rows don't jump on every signal update. Hidden SSIDs left out.
    readonly property var networks: sortNetworks(wifiNetworks.filter(n => n.name !== ""))
    readonly property WifiNetwork activeWifi: networks.find(n => n.connected) ?? null
    readonly property string activeName: activeWifi ? activeWifi.name : ""
    // SSID of the last attempt that failed; cleared when the next one starts
    property string failedName: ""

    // Wired
    readonly property bool hasWired: wiredDevice !== null
    readonly property bool wiredLink: wiredDevice ? wiredDevice.hasLink : false
    readonly property bool wiredConnected: wiredDevice ? wiredDevice.connected && wiredDevice.hasLink : false

    // Connectivity is Unknown while NetworkManager's check is off: then any
    // connected device counts as online
    readonly property bool online: Networking.connectivity === NetworkConnectivity.Full || Networking.connectivity === NetworkConnectivity.Unknown && allDevices.some(d => d.connected)
    readonly property bool limited: Networking.connectivity === NetworkConnectivity.Limited || Networking.connectivity === NetworkConnectivity.Portal

    // The attempt being watched for failure, the profiles it had before, and
    // whether a key was sent
    property WifiNetwork attempt: null
    property var settingsBefore: []
    property bool attemptWithKey: false
    // The device whose scanner this file turned on
    property WifiDevice scanning: null

    function pickDevice(type: int): var {
        const list = allDevices.filter(d => d.type === type);
        return list.find(d => d.connected) ?? (type === DeviceType.Wired ? list.find(d => d.hasLink) : undefined) ?? list[0] ?? null;
    }

    function signalBars(n: var): int {
        return Math.min(4, 1 + Math.floor(n.signalStrength * 4));
    }

    function sortNetworks(list: var): var {
        return list.sort((a, b) => (b.connected - a.connected) || (b.known - a.known) || (signalBars(b) - signalBars(a)) || a.name.localeCompare(b.name));
    }

    function setWifi(enabled: bool): void {
        Networking.wifiEnabled = enabled;
    }

    function secured(n: var): bool {
        return n.security !== WifiSecurityType.Open && n.security !== WifiSecurityType.Owe;
    }

    // Takes a WPA/WPA2/WPA3-Personal key (connectWithPsk accepts only these)
    function takesKey(n: var): bool {
        return n.security === WifiSecurityType.WpaPsk || n.security === WifiSecurityType.Wpa2Psk || n.security === WifiSecurityType.Sae;
    }

    // Saved profiles connect whatever their type; new ones only open or Personal
    function supported(n: var): bool {
        return n.known || n.security === WifiSecurityType.Open || n.security === WifiSecurityType.Owe || takesKey(n);
    }

    function needsPassword(n: var): bool {
        return !n.known && takesKey(n);
    }

    // A click asks for the key: new Personal network, or the last attempt on it
    // failed (key changed)
    function asksPassword(n: var): bool {
        return takesKey(n) && (!n.known || failedName === n.name);
    }

    // WPA keys are 8-63 characters or 64 hex digits; SAE takes any length.
    // NetworkManager refuses others without a state change.
    function keyValid(n: var, key: string): bool {
        if (n.security === WifiSecurityType.Sae)
            return key.length > 0;
        return key.length >= 8 && key.length <= 63 || /^[0-9a-fA-F]{64}$/.test(key);
    }

    function stateText(n: var): string {
        if (n.connected)
            return "Connected";
        if (n.state === ConnectionState.Connecting)
            return "Connecting…";
        if (n.state === ConnectionState.Disconnecting)
            return "Disconnecting…";
        if (failedName === n.name)
            return takesKey(n) ? "Wrong password?" : "Failed";
        if (!supported(n))
            return n.security === WifiSecurityType.Wpa2Eap || n.security === WifiSecurityType.WpaEap || n.security === WifiSecurityType.Wpa3SuiteB192 ? "802.1X: not yet" : "Not supported";
        if (n.known)
            return "Saved";
        if (n.security === WifiSecurityType.Sae)
            return "WPA3";
        if (n.security === WifiSecurityType.Wpa2Psk)
            return "WPA2";
        if (n.security === WifiSecurityType.WpaPsk)
            return "WPA";
        return "Open";
    }

    // Takes var: the linter can't resolve the type of a typed network's state
    function disconnected(n: var): bool {
        return n.state === ConnectionState.Disconnected;
    }

    function networkByName(name: string): var {
        return networks.find(n => n.name === name) ?? null;
    }

    // Connecting or disconnecting an already connected or changing network
    // only logs an error in Quickshell, hence the state checks
    function connect(n: var): void {
        if (!n || n.connected || n.stateChanging || !supported(n))
            return;
        begin(n, false);
        n.connect();
    }

    function connectWithPassword(n: var, key: string): void {
        if (!n || n.connected || n.stateChanging || !takesKey(n) || !keyValid(n, key))
            return;
        begin(n, true);
        n.connectWithPsk(key);
    }

    function disconnect(n: var): void {
        if (n && n.connected && !n.stateChanging)
            n.disconnect();
    }

    function forget(n: var): void {
        if (n && n.known)
            n.forget();
    }

    function begin(n: var, withKey: bool): void {
        failedName = "";
        settingsBefore = Array.from(n.nmSettings);
        attemptWithKey = withKey;
        attempt = n;
        attemptTimeout.restart();
    }

    // A failed key attempt removes only the profiles it created, so a wrong
    // key isn't kept; an existing profile (key changed) stays
    function finish(ok: bool): void {
        attemptTimeout.stop();
        const n = attempt;
        attempt = null;
        if (ok || !n)
            return;
        failedName = n.name;
        if (attemptWithKey)
            for (const s of n.nmSettings)
                if (!settingsBefore.includes(s))
                    s.forget();
    }

    function updateScanner(): void {
        const want = scanWanted && wifiEnabled ? wifiDevice : null;
        if (scanning && scanning !== want)
            scanning.scannerEnabled = false;
        if (want)
            want.scannerEnabled = true;
        scanning = want;
    }

    onScanWantedChanged: updateScanner()
    onWifiEnabledChanged: updateScanner()
    onWifiDeviceChanged: updateScanner()

    // Failure: Disconnected without Connected first (the usual path is
    // Connecting, Disconnecting, Disconnected), or connectionFailed, which
    // isn't sent for every failure
    Connections {
        target: root.attempt

        function onStateChanged(): void {
            if (root.attempt.connected)
                root.finish(true);
            else if (root.disconnected(root.attempt))
                root.finish(false);
        }

        function onConnectionFailed(): void {
            root.finish(false);
        }
    }

    // A refused D-Bus call (e.g. polkit) only logs, and SAE can wait for a key
    // that never comes: give up after a while. Longer than NM's own DHCP
    // timeout (45 s by default) plus association, so a slow but working
    // network isn't cut off and its new profile deleted
    Timer {
        id: attemptTimeout

        interval: 60000
        onTriggered: root.finish(false)
    }
}
