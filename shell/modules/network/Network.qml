pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Networking
import Quickshell.Io

import qs.services

// NetworkManager through Quickshell.Networking: wired state, Wi-Fi on/off,
// scan, connect to saved, open and WPA/WPA2/WPA3-Personal networks (the key is
// saved with the new profile), disconnect, forget. Saved profiles of any type
// (Enterprise, hidden) connect from here too. No secret agent: a prompt
// NetworkManager raises later (key changed) shows up as a failed connect, and
// the view asks again.
//
// New profiles Quickshell can't create (WPA/WPA2-Enterprise 802.1X, hidden
// SSIDs) go through the system's nmcli (join()): it must match the running
// NetworkManager, so it isn't bundled. `connection add` writes the profile
// without secrets, `connection up ... passwd-file /dev/stdin` reads them from
// the process's stdin and acts as a short-lived secret agent; NetworkManager
// saves them into the profile. Secrets never go on a command line.
//
// The connected network's details (local address, band and channel, rate)
// come from nmcli too (readDetails()), only when the view asks; without nmcli
// there are none. Never the public address: nothing here asks the internet.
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
    // Set by the view while it is open. Scanning without it shows only saved
    // and active networks.
    property bool scanWanted: false
    // Sorted by keys that rarely change (connected, saved, signal in 4 steps,
    // name), so rows don't jump on every signal update. Hidden SSIDs left out.
    readonly property var networks: sortNetworks(wifiNetworks.filter(n => n.name !== ""))
    readonly property WifiNetwork activeWifi: networks.find(n => n.connected) ?? null
    readonly property string activeName: activeWifi ? activeWifi.name : ""
    // SSID of the last attempt that failed; cleared when the next one starts
    property string failedName: ""

    // Joining a new network through nmcli (join()), one at a time. Found by
    // Tools' look-up at start (off until it ran), and cleared when nmcli
    // fails to start for a join.
    property bool nmcliAvailable: Tools.path("nmcli") !== ""
    property bool joinBusy: false
    // Why the last join failed, for the form; empty while busy, after
    // success and after a cancel
    property string joinError: ""
    // A join may start: nmcli is there, and neither a join nor an attempt of
    // part 1 is running
    readonly property bool canJoin: nmcliAvailable && !joinBusy && attempt === null
    // Inner authentication (phase 2) per EAP method, as NetworkManager names
    // them: PEAP carries EAP methods, TTLS the plain ones
    readonly property var phase2Methods: ({
            peap: ["mschapv2", "gtc"],
            ttls: ["pap", "mschapv2", "mschap", "chap"]
        })

    // Ends every join that started, also a cancelled one (ok false, no error)
    signal joinFinished(bool ok)

    // The connected Wi-Fi network's details, read by readDetails(): { address
    // (local IPv4), frequency (MHz), channel, rate (Mb/s) }, each missing
    // while unknown; empty without nmcli
    property var details: ({})

    // Wired
    readonly property bool hasWired: wiredDevice !== null
    readonly property bool wiredLink: wiredDevice ? wiredDevice.hasLink : false
    readonly property bool wiredConnected: wiredDevice ? wiredDevice.connected && wiredDevice.hasLink : false
    // The link's speed in Mb/s; 0 while unknown
    readonly property int wiredSpeed: wiredDevice ? wiredDevice.linkSpeed : 0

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

    // The running join: its SSID, kind ("open", "psk", "eap"), profile UUID,
    // nmcli step ("add", "up", "modify"), the `connection up` command and the
    // text for its stdin (kept only until it is written). joinId tells a
    // queued step of an ended join from the current one.
    property string joinName: ""
    property string joinKind: ""
    property string joinUuid: ""
    property string joinStage: ""
    property var upCommand: []
    property string pendingSecrets: ""
    property int joinId: 0
    property bool stepStarted: false
    // Set by cancelJoin() and the timeout; abortError is what the form shows
    property bool aborted: false
    property string abortError: ""
    // Profiles of failed joins still to delete, one nmcli run each
    property var deleteQueue: []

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

    // WPA/WPA2-Enterprise. WPA3 Suite-B 192 needs EAP-TLS (certificates),
    // dynamic WEP and LEAP are obsolete: not offered.
    function enterprise(n: var): bool {
        return n.security === WifiSecurityType.Wpa2Eap || n.security === WifiSecurityType.WpaEap;
    }

    // A new Enterprise network: a click opens the join form
    function joinable(n: var): bool {
        return !n.known && enterprise(n) && nmcliAvailable;
    }

    // The row of the network being joined waits for the join
    function joining(n: var): bool {
        return joinBusy && n.name === joinName;
    }

    // Saved profiles connect whatever their type; new ones open, Personal, or
    // Enterprise through the join form
    function supported(n: var): bool {
        return n.known || n.security === WifiSecurityType.Open || n.security === WifiSecurityType.Owe || takesKey(n) || joinable(n);
    }

    function needsPassword(n: var): bool {
        return !n.known && takesKey(n);
    }

    // A click asks for the key: new Personal network, or the last attempt on it
    // failed (key changed)
    function asksPassword(n: var): bool {
        return takesKey(n) && (!n.known || failedName === n.name);
    }

    // WPA keys are 8-63 bytes or 64 hex digits; SAE takes any length.
    // NetworkManager refuses others without a state change.
    function keyValid(n: var, key: string): bool {
        return key !== "" && keyHint(n, key) === "";
    }

    // What is wrong with a key typed so far, for the form; "" when it would
    // do (or nothing is typed yet)
    function keyHint(n: var, key: string): string {
        return n.security === WifiSecurityType.Sae ? "" : pskHint(key);
    }

    function pskHint(key: string): string {
        const bytes = byteLength(key);
        if (bytes === 0 || bytes >= 8 && bytes <= 63 || /^[0-9a-fA-F]{64}$/.test(key))
            return "";
        return bytes < 8 ? "At least 8 characters" : "At most 63 characters";
    }

    // UTF-8 length: NetworkManager counts bytes, not characters
    function byteLength(text: string): int {
        return encodeURIComponent(text).replace(/%[0-9A-F]{2}/g, "x").length;
    }

    // The last attempt on it failed, and nothing newer is under way
    function failed(n: var): bool {
        return failedName === n.name && !joining(n) && !n.connected && !n.stateChanging;
    }

    // A row's second line: progress, a failure, or what the network needs
    // from the user; "" when it has nothing to say (a new open or Personal
    // network: the lock already tells them apart)
    function stateText(n: var): string {
        if (joining(n))
            return "Joining…";
        if (n.connected)
            return "Connected";
        if (n.state === ConnectionState.Connecting)
            return "Connecting…";
        if (n.state === ConnectionState.Disconnecting)
            return "Disconnecting…";
        if (failed(n))
            return takesKey(n) ? "Wrong password?" : "Failed";
        if (n.known)
            return "Saved";
        if (enterprise(n))
            return nmcliAvailable ? "Enterprise" : "Needs nmcli for 802.1X";
        if (n.security === WifiSecurityType.StaticWep || n.security === WifiSecurityType.DynamicWep)
            return "WEP · unsupported";
        return supported(n) ? "" : "Unsupported";
    }

    // The security as a word, for an open row
    function securityText(n: var): string {
        switch (n.security) {
        case WifiSecurityType.Sae:
            return "WPA3";
        case WifiSecurityType.Wpa2Psk:
            return "WPA2";
        case WifiSecurityType.WpaPsk:
            return "WPA";
        case WifiSecurityType.Wpa2Eap:
        case WifiSecurityType.WpaEap:
            return "802.1X";
        case WifiSecurityType.StaticWep:
        case WifiSecurityType.DynamicWep:
            return "WEP";
        case WifiSecurityType.Owe:
            return "OWE";
        }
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
        if (!n || joinBusy || n.connected || n.stateChanging || !supported(n))
            return;
        begin(n, false);
        n.connect();
    }

    function connectWithPassword(n: var, key: string): void {
        if (!n || joinBusy || n.connected || n.stateChanging || !takesKey(n) || !keyValid(n, key))
            return;
        begin(n, true);
        n.connectWithPsk(key);
    }

    function disconnect(n: var): void {
        if (n && n.connected && !n.stateChanging)
            n.disconnect();
    }

    function forget(n: var): void {
        if (n && n.known && !joining(n))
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

    // A field a join still needs is empty (the form's Join waits for it):
    // the SSID, a WPA key, for 802.1X the username, password and a picked CA file
    function joinMissing(o: var): bool {
        return o.ssid === "" || o.security === "psk" && o.password === "" || o.security === "eap" && (o.identity === "" || o.password === "" || o.ca === "file" && o.caPath === "");
    }

    // What is wrong with the values typed, for the form; empty when nothing
    // is (an empty field is joinMissing's). Only what NetworkManager itself
    // needs: an SSID of 1-32 bytes, a WPA key, a CA file's absolute path.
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
            if (o.ca === "file" && o.caPath !== "" && !expandHome(o.caPath).startsWith("/"))
                return "Certificate: absolute path";
        }
        return "";
    }

    function expandHome(path: string): string {
        return path.startsWith("~/") ? Quickshell.env("HOME") + path.slice(1) : path;
    }

    // A value for nmcli's passwd-file: it unescapes backslashes and 3-digit
    // octal, and strips unescaped whitespace at either end of the value
    function passwdValue(value: string): string {
        const octal = {
            " ": "\\040",
            "\t": "\\011",
            "\n": "\\012",
            "\v": "\\013",
            "\f": "\\014",
            "\r": "\\015"
        };
        return value.replace(/\\/g, "\\\\").replace(/[ \t\n\v\f\r]/g, c => octal[c]);
    }

    function newUuid(): string {
        return "xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx".replace(/[xy]/g, c => {
            const r = Math.floor(Math.random() * 16);
            return (c === "x" ? r : r & 3 | 8).toString(16);
        });
    }

    // Joins a new network, on its own (hidden) or from the scan list:
    // { ssid, hidden, security: "open" | "psk" | "eap", password,
    // eap: "peap" | "ttls", phase2 (one of phase2Methods[eap]), identity,
    // anonymousIdentity, ca: "system" | "file" | "none", caPath, domain }.
    // Optional 802.1X fields are empty strings. Returns false if it didn't
    // start; the result comes as joinFinished(), a failure with joinError.
    //
    // The profile is added with autoconnect off, or NetworkManager would try
    // it without secrets and race `connection up`; it is turned on once up
    // succeeds. Any failure or cancel deletes the profile: NetworkManager
    // saves the secrets before it checks them, so a wrong one would stay.
    function join(o: var): bool {
        if (!canJoin || joinMissing(o) || joinProblem(o) !== "")
            return false;
        failedName = "";
        joinError = "";
        joinId++;
        joinName = o.ssid;
        joinKind = o.security;
        joinUuid = newUuid();
        aborted = false;
        abortError = "";

        const add = ["nmcli", "connection", "add", "type", "wifi", "con-name", o.ssid, "ssid", o.ssid, "connection.uuid", joinUuid, "connection.autoconnect", "no"];
        if (o.hidden)
            add.push("wifi.hidden", "yes");
        if (o.security === "psk") {
            add.push("wifi-sec.key-mgmt", "wpa-psk");
        } else if (o.security === "eap") {
            add.push("wifi-sec.key-mgmt", "wpa-eap", "802-1x.eap", o.eap, "802-1x.phase2-auth", o.phase2, "802-1x.identity", o.identity);
            if (o.anonymousIdentity !== "")
                add.push("802-1x.anonymous-identity", o.anonymousIdentity);
            if (o.domain !== "")
                add.push("802-1x.domain-suffix-match", o.domain);
            if (o.ca === "system")
                add.push("802-1x.system-ca-certs", "yes");
            else if (o.ca === "file")
                add.push("802-1x.ca-cert", expandHome(o.caPath));
        }

        // nmcli's agent hands NetworkManager what the file holds; for
        // PEAP/TTLS it asks for the identity too, and cancels without it
        const up = ["nmcli", "connection", "up", "uuid", joinUuid];
        if (wifiDevice && wifiDevice.name !== "")
            up.push("ifname", wifiDevice.name);
        if (o.security === "psk") {
            pendingSecrets = `802-11-wireless-security.psk:${passwdValue(o.password)}\n`;
        } else if (o.security === "eap") {
            pendingSecrets = `802-1x.identity:${passwdValue(o.identity)}\n802-1x.password:${passwdValue(o.password)}\n`;
        } else {
            pendingSecrets = "";
        }
        if (pendingSecrets !== "")
            up.push("passwd-file", "/dev/stdin");
        upCommand = up;

        joinBusy = true;
        runStep("add", add);
        return true;
    }

    function cancelJoin(): void {
        abortJoin("");
    }

    function abortJoin(error: string): void {
        if (!joinBusy || aborted)
            return;
        aborted = true;
        abortError = error;
        // SIGTERM; the step's exit ends the join. Between steps nothing runs.
        if (step.running)
            step.running = false;
        else
            endJoin(false, error);
    }

    function runStep(stage: string, command: var): void {
        joinStage = stage;
        stepStarted = false;
        step.command = command;
        step.stdinEnabled = stage === "up" && pendingSecrets !== "";
        step.running = true;
        // `connection up` has nmcli's own timeout (90 s, exit 3); add and
        // modify may wait for a polkit prompt nobody answers
        if (stage === "up")
            stepTimeout.stop();
        else
            stepTimeout.restart();
    }

    // Queued with Qt.callLater, after the last step's Process has sent all
    // its signals
    function nextStep(id: int, stage: string): void {
        if (id !== joinId || !joinBusy || aborted)
            return;
        if (stage === "up")
            runStep("up", upCommand);
        else
            runStep("modify", ["nmcli", "connection", "modify", "uuid", joinUuid, "connection.autoconnect", "yes"]);
    }

    function stepExited(code: int, errors: string): void {
        if (!joinBusy)
            return;
        stepTimeout.stop();
        if (aborted) {
            endJoin(false, abortError);
        } else if (code !== 0) {
            console.warn(`network: nmcli connection ${joinStage} failed (${code}): ${errorLine(errors)}`);
            endJoin(false, joinErrorText(code, errors));
        } else if (joinStage === "add") {
            Qt.callLater(nextStep, joinId, "up");
        } else if (joinStage === "up") {
            Qt.callLater(nextStep, joinId, "modify");
        } else {
            endJoin(true, "");
        }
    }

    function stepFailedToStart(): void {
        if (!joinBusy)
            return;
        if (aborted) {
            endJoin(false, abortError);
            return;
        }
        nmcliAvailable = false;
        endJoin(false, "nmcli not found");
    }

    function endJoin(ok: bool, error: string): void {
        stepTimeout.stop();
        pendingSecrets = "";
        // Deleted even when add failed: it may have been refused after the
        // profile was written. Exit 10 (not found) is fine.
        if (!ok && (joinStage !== "add" || stepStarted))
            deleteProfile(joinUuid);
        joinStage = "";
        joinError = error;
        joinBusy = false;
        joinFinished(ok);
    }

    // nmcli's error line ("Error: ..."), else its first line
    function errorLine(errors: string): string {
        const lines = errors.split("\n").map(l => l.trim()).filter(l => l !== "");
        const line = lines.find(l => l.startsWith("Error:")) ?? lines[0] ?? "";
        return line.replace(/^Error: */, "");
    }

    // nmcli runs with LC_ALL=C, so its messages are fixed English
    function joinErrorText(code: int, errors: string): string {
        if (/Insufficient privileges|Not authorized/.test(errors))
            return "Not allowed (polkit)";
        if (code === 8)
            return "NetworkManager isn't running";
        if (joinStage === "up") {
            if (code === 3)
                return "Timed out (wrong password?)";
            if (/Wi-Fi network could not be found/.test(errors))
                return "Network not found";
            if (/Secrets were required|802\.1X supplicant/.test(errors))
                return joinKind === "eap" ? "Wrong username or password?" : "Wrong password?";
        }
        return errorLine(errors) || `nmcli failed (exit ${code})`;
    }

    function deleteProfile(uuid: string): void {
        deleteQueue = deleteQueue.concat([uuid]);
        nextDelete();
    }

    function nextDelete(): void {
        if (remover.running || deleteQueue.length === 0)
            return;
        remover.command = ["nmcli", "connection", "delete", "uuid", deleteQueue[0]];
        deleteQueue = deleteQueue.slice(1);
        remover.running = true;
    }

    // Reads the connected network's details anew (the view asks when they
    // show); the cached scan list, no rescan
    function readDetails(): void {
        details = {};
        if (!nmcliAvailable || !wifiDevice || wifiDevice.name === "")
            return;
        addressReader.command = ["nmcli", "-t", "-f", "IP4.ADDRESS", "device", "show", wifiDevice.name];
        linkReader.command = ["nmcli", "-t", "-f", "IN-USE,FREQ,CHAN,RATE", "device", "wifi", "list", "--rescan", "no", "ifname", wifiDevice.name];
        addressReader.running = true;
        linkReader.running = true;
    }

    // `IP4.ADDRESS[1]:192.168.1.23/24` -> { address: "192.168.1.23" }
    function parseAddress(text: string): var {
        const line = text.split("\n").find(l => l.startsWith("IP4.ADDRESS"));
        if (!line)
            return {};
        const address = line.slice(line.indexOf(":") + 1).split("/")[0];
        return address !== "" ? {
            address: address
        } : {};
    }

    // The access point in use (`*:5220 MHz:44:866 Mbit/s`) -> { frequency,
    // channel, rate }; none of these values holds a colon
    function parseLink(text: string): var {
        const line = text.split("\n").find(l => l.startsWith("*:"));
        if (!line)
            return {};
        const [, freq, chan, rate] = line.split(":").map(v => parseInt(v));
        const out = {};
        if (freq > 0)
            out.frequency = freq;
        if (chan > 0)
            out.channel = chan;
        if (rate > 0)
            out.rate = rate;
        return out;
    }

    function addDetails(part: var): void {
        details = Object.assign({}, details, part);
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

    // One join step at a time: add, up, modify
    Process {
        id: step

        // The linter types a JS object as QVariantMap, the property is a
        // QVariantHash; QML converts it at runtime.
        // qmllint disable incompatible-type
        environment: ({
                LC_ALL: "C"
            })
        // qmllint enable incompatible-type

        // Secrets go to `connection up` on stdin; turning stdin off closes it
        // once the buffer is written, and nmcli reads the file to EOF
        onStarted: {
            root.stepStarted = true;
            if (root.joinStage === "up" && root.pendingSecrets !== "") {
                step.write(root.pendingSecrets);
                root.pendingSecrets = "";
                step.stdinEnabled = false;
            }
        }
        onExited: code => root.stepExited(code, stepErrors.text)
        // A failed start (nmcli missing) sends no exited()
        onRunningChanged: if (!running && !root.stepStarted)
            root.stepFailedToStart()

        stdout: StdioCollector {}
        stderr: StdioCollector {
            id: stepErrors
        }
    }

    // A failed join's profile, with the secret NetworkManager saved
    Process {
        id: remover

        // qmllint disable incompatible-type
        environment: ({
                LC_ALL: "C"
            })
        // qmllint enable incompatible-type

        // 10: gone already
        onExited: code => {
            if (code !== 0 && code !== 10)
                console.warn(`network: nmcli connection delete failed (${code}): ${root.errorLine(removerErrors.text)}`);
        }
        // Also after a failed start, which sends no exited()
        onRunningChanged: if (!running)
            Qt.callLater(root.nextDelete)

        stdout: StdioCollector {}
        stderr: StdioCollector {
            id: removerErrors
        }
    }

    // The details' two reads (readDetails())
    Process {
        id: addressReader

        // qmllint disable incompatible-type
        environment: ({
                LC_ALL: "C"
            })
        // qmllint enable incompatible-type

        stdout: StdioCollector {
            onStreamFinished: root.addDetails(root.parseAddress(text))
        }
    }

    Process {
        id: linkReader

        // qmllint disable incompatible-type
        environment: ({
                LC_ALL: "C"
            })
        // qmllint enable incompatible-type

        stdout: StdioCollector {
            onStreamFinished: root.addDetails(root.parseLink(text))
        }
    }

    Timer {
        id: stepTimeout

        interval: 90000
        onTriggered: root.abortJoin("Timed out (permission prompt?)")
    }
}
