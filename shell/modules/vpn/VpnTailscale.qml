import QtQuick
import Quickshell

import qs.lib
import qs.services

import "TailscaleStatus.js" as TailscaleStatus

// The VPN panel's Tailscale source: `tailscale status --json`, its exit
// nodes as rows (vpn.exitNodes), the switch as a bare `tailscale up` /
// `down` (any flag makes `up` demand all of the user's non-default flags).
// While shown, `tailscale debug watch-ipn` says when to read the status
// again (1 s after its last line), with a poll every 60 s; once the watcher
// gave up, every 5 s while the panel shows, 30 s otherwise. Logged out, the
// panel's Log in runs a bare `tailscale up`, and the login link the status
// then carries opens in the browser (https only; the link stays in here,
// out of the log and the launch's description). Every run but the watcher
// is under coreutils' `timeout`; what tailscale writes is never logged (only the
// kind of a failure and its exit code). Vpn.qml makes one and binds `live`,
// `viewing`, `listed`, `auto`.
Scope {
    id: root

    readonly property string kind: "tailscale"
    property bool live: false
    property bool viewing: false
    property bool listed: false
    property bool auto: false

    // The last good status (holds the login link: never logged or shown)
    property var status: null
    property bool found: false
    readonly property bool shown: live && (listed || auto && found)
    // "probing", "ready", "login", "approval", "missing", "daemon", "unknown"
    property string state: "probing"
    // What is missing, while `state` is "missing"
    property string missingNote: ""
    // The running action ("up", "down", "pick", "login") and its row
    property string action: ""
    property string actionId: ""
    // A failed action: { text, hint }
    property var failed: null
    // The watcher gave up
    property bool watchDown: false
    property real probedAt: 0

    readonly property string mode: Settings.valueAt("vpn.exitNodes") ?? "city"
    readonly property string user: Quickshell.env("USER") ?? "$USER"
    readonly property bool busy: actionJob.busy
    readonly property string backend: status?.BackendState ?? ""
    readonly property string loginUrl: TailscaleStatus.loginUrl(status)

    readonly property var source: {
        const rows = TailscaleStatus.exitNodes(status, mode).map(r => busy && action === "pick" && actionId === r.id ? Object.assign(r, {
                    connecting: true,
                    detail: "Connecting…"
                }) : r);
        const notes = {
            missing: missingNote,
            daemon: "tailscaled isn't running",
            login: "Logged out",
            approval: "Waiting for admin approval",
            unknown: "No status"
        };
        const running = backend === "Running";
        return {
            kind: kind,
            title: "Tailscale",
            status: state,
            note: failed !== null ? failed.text : notes[state] ?? "",
            noteBad: failed !== null || state === "missing" || state === "daemon",
            hint: failed !== null ? failed.hint : "",
            connected: state === "ready" && running,
            connecting: state === "ready" && backend === "Starting" || busy && action === "up",
            busy: busy,
            canToggle: state === "ready" || state === "login",
            canPick: state === "ready",
            rowButtons: false,
            subtitle: running ? TailscaleStatus.subtitle(status) : "",
            listTitle: "Exit nodes",
            rows: state === "ready" ? rows : [],
            emptyText: "",
            killSwitch: null,
            canLogin: state === "login",
            loginText: loginUrl !== "" ? "Open login page" : "Log in"
        };
    }

    function list(): void {
        statusJob.run();
    }

    function probe(): void {
        if (!live || shown || !auto || Date.now() - probedAt < 30000)
            return;
        probedAt = Date.now();
        statusJob.run();
    }

    function refresh(): void {
        if (shown)
            list();
        else
            probe();
    }

    function act(name: string, id: string, argv: var): void {
        if (!shown || busy)
            return;
        failed = null;
        action = name;
        actionId = id;
        actionJob.command = argv;
        actionJob.run();
    }

    // Bare up and down: a flag would ask for every non-default one
    function toggle(on: bool): void {
        if (on && state === "login")
            login();
        else
            act(on ? "up" : "down", "", ["timeout", "45", "tailscale", on ? "up" : "down"]);
    }

    function pick(id: string): void {
        act("pick", id, ["timeout", "30", "tailscale", "set", `--exit-node=${id === TailscaleStatus.noExitNode ? "" : id}`]);
    }

    // The login link when the status has one, else a bare `up` (it waits
    // for the login, up to 120 s; the status shows the link meanwhile)
    function login(): void {
        if (!shown)
            return;
        if (loginUrl !== "") {
            Launch.run(["xdg-open", loginUrl], {
                keep: false,
                why: "login link",
                name: "Tailscale login",
                id: "xdg-open"
            });
            return;
        }
        act("login", "", ["timeout", "120", "tailscale", "up"]);
        later.restart();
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

    function fail(what: string, code: int, err: string): var {
        const f = TailscaleStatus.failure(code, err);
        Log.warnOnce("vpn", `tailscale ${what} ${f.kind} ${code}`, `tailscale ${what}: ${f.kind} (exit ${code})`);
        return f;
    }

    onShownChanged: {
        failed = null;
        watchDown = false;
    }
    onLiveChanged: if (live)
        Qt.callLater(probe)
    Component.onCompleted: if (live)
        Qt.callLater(probe)

    Job {
        id: statusJob

        command: ["timeout", "10", "tailscale", "status", "--json"]
        onFinished: (code, out, err) => {
            if (!root.live)
                return;
            const s = code === 0 ? TailscaleStatus.parse(out) : null;
            if (s !== null) {
                // A failure said is old news once the state moved on
                if (s.BackendState !== root.backend)
                    root.failed = null;
                root.status = s;
                root.found = true;
                root.state = TailscaleStatus.state(s);
                return;
            }
            const f = code === 0 ? {
                kind: "unknown"
            } : root.fail("status", code, err);
            root.status = null;
            if (!root.gone(f))
                root.state = "unknown";
        }
    }

    Job {
        id: actionJob

        onFinished: (code, out, err) => {
            if (code !== 0 && root.live) {
                const f = root.fail(root.action, code, err);
                if (!root.gone(f))
                    root.failed = {
                        text: f.text,
                        hint: f.kind === "denied" ? `sudo tailscale set --operator=${root.user}` : ""
                    };
            }
            root.action = "";
            root.actionId = "";
            if (root.shown)
                root.list();
        }
    }

    // A login's `up` puts the link in the status a moment later
    Timer {
        id: later

        interval: 1500
        onTriggered: if (root.shown)
            root.list()
    }

    Supervised {
        command: ["tailscale", "debug", "watch-ipn", "--peer-patches=false"]
        wanted: root.shown && root.state !== "missing"
        backoff: [1000, 5000, 30000]
        retries: 3
        resetAfter: 60000
        onLine: debounce.restart()
        onGaveUp: root.watchDown = true
        onFailedStart: root.watchDown = true
    }

    Timer {
        id: debounce

        interval: 1000
        onTriggered: if (root.shown)
            root.list()
    }

    Timer {
        interval: root.watchDown ? (root.viewing ? 5000 : 30000) : 60000
        repeat: true
        triggeredOnStart: true
        running: root.shown
        onTriggered: root.list()
    }
}
