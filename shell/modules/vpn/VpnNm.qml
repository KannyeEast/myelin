import QtQuick
import Quickshell

import qs.lib

import "../../lib/Exit.js" as Exit
import "NmProfiles.js" as NmProfiles

// The VPN panel's NetworkManager source: the VPN and WireGuard profiles
// (`nmcli connection show`), each connected and disconnected by its uuid.
// While shown, `nmcli monitor` says when to list them again (300 ms after
// its last line), with a poll every 60 s (30 s while the panel shows) in
// case it missed one. A profile that needs a password NetworkManager has no
// agent for asks for it (`asking`); the typed values go to `connection up`
// on stdin as a passwd-file (Job.input), never on argv, and are kept
// nowhere. Every nmcli runs with LC_ALL=C, each but `nmcli monitor` under
// coreutils' `timeout`;
// what it writes is never logged (only the kind of a failure and its exit
// code). Vpn.qml makes one and binds `live`, `viewing`, `listed`, `auto`.
Scope {
    id: root

    readonly property string kind: "nm"
    property bool live: false
    property bool viewing: false
    property bool listed: false
    property bool auto: false

    // The profiles of the last good list; `present`: it had one
    property var profiles: []
    readonly property bool present: found
    property bool found: false
    readonly property bool shown: live && (listed || auto && found)
    // "probing", "ready", "missing" (no nmcli), "daemon" (NetworkManager
    // isn't running), "unknown"
    property string state: "probing"
    // What is missing, while `state` is "missing"
    property string missingNote: ""
    // The profile an up or down runs for and what it is
    property string actionId: ""
    property string action: ""
    // A failed action: { id, text }
    property var failed: null
    // The profile asking for secrets: { id, asks: [{ id, label }], wrong }
    property var asking: null
    // Secrets went with the running up
    property bool sentSecrets: false
    // When the last probe ran (ms)
    property real probedAt: 0

    readonly property var env: ({
            LC_ALL: "C"
        })
    readonly property bool busy: upJob.busy || downJob.busy

    readonly property var source: {
        const rows = profiles.map(p => {
            const up = busy && actionId === p.uuid && action === "up" || p.state === "activating";
            const bad = failed !== null && failed.id === p.uuid;
            const ask = asking !== null && asking.id === p.uuid ? asking : null;
            return {
                id: p.uuid,
                name: p.name,
                detail: bad ? failed.text : up ? "Connecting…" : p.type === "wireguard" ? "WireGuard" : "VPN",
                current: p.active && p.state === "activated",
                connecting: up,
                offline: false,
                error: bad,
                asks: ask !== null ? ask.asks : [],
                wrong: ask !== null && ask.wrong
            };
        });
        const on = rows.filter(r => r.current).map(r => r.name);
        return {
            kind: kind,
            title: "NetworkManager",
            status: state,
            note: state === "missing" ? missingNote : state === "daemon" ? "NetworkManager isn't running" : "",
            noteBad: state === "missing" || state === "daemon",
            hint: "",
            connected: on.length > 0,
            connecting: rows.some(r => r.connecting),
            busy: busy,
            canToggle: state === "ready" && profiles.length === 1,
            canPick: state === "ready",
            rowButtons: true,
            subtitle: on.length > 0 ? on.join(", ") : rows.length > 0 ? "Pick a profile to connect" : "",
            listTitle: "Profiles",
            rows: rows,
            emptyText: state === "ready" && rows.length === 0 ? "No VPN profiles" : "",
            killSwitch: null,
            canLogin: false,
            loginText: ""
        };
    }

    function list(): void {
        listJob.run();
    }

    // Looks for profiles while not shown: at most once per 30 s
    function probe(): void {
        if (!live || shown || !auto || Date.now() - probedAt < 30000)
            return;
        probedAt = Date.now();
        listJob.run();
    }

    function refresh(): void {
        if (shown)
            list();
        else
            probe();
    }

    function toggle(on: bool): void {
        if (on && profiles.length === 1)
            pick(profiles[0].uuid);
        else if (!on)
            for (const p of profiles.filter(x => x.active))
                drop(p.uuid);
    }

    function pick(id: string): void {
        up(id, "");
    }

    function drop(id: string): void {
        if (!shown || busy)
            return;
        failed = null;
        actionId = id;
        action = "down";
        downJob.command = ["timeout", "40", "nmcli", "--wait", "30", "connection", "down", "uuid", id];
        downJob.run();
    }

    // The values typed for `id`'s asks: { <entry id>: text }; used once
    function answer(id: string, values: var): void {
        if (asking === null || asking.id !== id)
            return;
        let secrets = "";
        for (const a of asking.asks)
            secrets += `${a.id}:${Nmcli.passwdValue(values[a.id] ?? "")}\n`;
        // A refusal before is old news once it is sent again
        asking = Object.assign({}, asking, {
            wrong: false
        });
        up(id, secrets);
    }

    function cancelAsk(): void {
        asking = null;
    }

    function up(id: string, secrets: string): void {
        if (!shown || busy)
            return;
        failed = null;
        if (secrets === "")
            asking = null;
        actionId = id;
        action = "up";
        sentSecrets = secrets !== "";
        upJob.command = ["timeout", "40", "nmcli", "--wait", "30", "connection", "up", "uuid", id].concat(sentSecrets ? ["passwd-file", "/dev/stdin"] : []);
        upJob.input = secrets;
        upJob.run();
    }

    // A failed list or action: logs its kind and exit code, never what
    // nmcli wrote
    function fail(what: string, code: int, err: string): var {
        const f = NmProfiles.failure(code, err, what === "up" && sentSecrets, Nmcli.commonError, Nmcli.errorLine);
        // A profile asking for its password is no failure
        if (f.kind !== "ask")
            Log.warnOnce("vpn", `nm ${what} ${f.kind} ${code}`, `nmcli connection ${what}: ${f.kind} (exit ${code})`);
        return f;
    }

    // A failure that says the tool or its daemon is gone: the state for it
    // (true), else false
    function gone(f: var): bool {
        if (f.kind !== "missing" && f.kind !== "daemon")
            return false;
        state = f.kind;
        if (f.kind === "missing")
            missingNote = f.text;
        return true;
    }

    function ended(what: string, code: int, err: string): void {
        const id = actionId;
        action = "";
        if (code === 0) {
            if (what === "up")
                asking = null;
        } else {
            const f = fail(what, code, err);
            gone(f);
            if (f.kind === "ask") {
                // Secrets sent but more wanted: ask for all of them again
                const before = sentSecrets && asking !== null && asking.id === id ? asking.asks : [];
                asking = {
                    id: id,
                    asks: before.concat(f.asks.filter(a => !before.some(b => b.id === a.id))),
                    wrong: false
                };
            } else if (f.kind === "wrong" && asking !== null && asking.id === id) {
                asking = Object.assign({}, asking, {
                    wrong: true
                });
            } else {
                asking = null;
                failed = {
                    id: id,
                    text: f.text
                };
            }
        }
        sentSecrets = false;
        if (shown)
            list();
    }

    onShownChanged: {
        if (!shown) {
            asking = null;
            failed = null;
        }
    }
    onLiveChanged: if (live)
        Qt.callLater(probe)
    Component.onCompleted: if (live)
        Qt.callLater(probe)

    Job {
        id: listJob

        command: ["timeout", "10", "nmcli", "-t", "-f", "NAME,UUID,TYPE,ACTIVE,DEVICE,STATE", "connection", "show"]
        environment: root.env
        onFinished: (code, out, err) => {
            if (!root.live)
                return;
            if (code === 0) {
                root.profiles = NmProfiles.profiles(out, Nmcli.fields);
                root.found = root.profiles.length > 0;
                root.state = "ready";
                return;
            }
            const f = root.fail("show", code, err);
            if (!root.gone(f))
                root.state = "unknown";
        }
    }

    Job {
        id: upJob

        environment: root.env
        onFinished: (code, out, err) => root.ended("up", code, err)
    }

    Job {
        id: downJob

        environment: root.env
        onFinished: (code, out, err) => root.ended("down", code, err)
    }

    Supervised {
        command: ["nmcli", "monitor"]
        environment: root.env
        wanted: root.shown
        backoff: [1000, 5000, 30000]
        resetAfter: 60000
        onLine: debounce.restart()
        onFailedStart: root.gone({
            kind: "missing",
            text: Exit.missingText(127, "nmcli")
        })
    }

    Timer {
        id: debounce

        interval: 300
        onTriggered: if (root.shown)
            root.list()
    }

    // The safety poll
    Timer {
        interval: root.viewing ? 30000 : 60000
        repeat: true
        triggeredOnStart: true
        running: root.shown
        onTriggered: root.list()
    }
}
