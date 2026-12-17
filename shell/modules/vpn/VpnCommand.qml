import QtQuick
import Quickshell

import qs.lib
import qs.services

import "WaybarJson.js" as WaybarJson

// The VPN panel's command source (vpn.command.*): the status command's last
// line, waybar's JSON, every vpn.command.interval seconds (0: one run that
// keeps writing lines, restarted after a crash); up, down and the kill
// switch as commands of their own. Each command but the continuous status
// runs under coreutils' `timeout`. What the commands write is never logged
// (only the kind of a failure and its exit code): a status may carry
// anything. A bad line, a failure or a time-out keeps the last good status
// (stale) and shows "No status". Vpn.qml makes one and binds `live`,
// `listed` and `auto`; nothing runs unless `shown`.
Scope {
    id: root

    readonly property string kind: "command"
    // The module is on
    property bool live: false
    // vpn.sources names it
    property bool listed: false
    // vpn.sources is empty: shown when found
    property bool auto: false

    readonly property var config: Settings.valueAt("vpn.command") ?? ({})
    readonly property var statusArgv: config.status ?? []
    readonly property var upArgv: config.up ?? []
    readonly property var downArgv: config.down ?? []
    readonly property var killArgv: config.killSwitch ?? []
    readonly property int interval: config.interval ?? 0
    // Found: a status command is set
    readonly property bool present: statusArgv.length > 0
    readonly property bool shown: live && (listed || auto && present)
    readonly property bool polling: shown && present && interval > 0
    readonly property bool continuous: shown && present && interval === 0

    // The last good status (WaybarJson.parse), null before one
    property var data: null
    // "probing" (no answer yet), "ready", "missing" (the command isn't
    // there), "unknown" (no good status lately)
    property string state: "probing"
    property string note: ""
    // The action running ("up", "down", "killSwitch") and the server an up
    // runs for
    property string action: ""
    property string actionServer: ""
    // A failed action's text and the row it was for ("" for the switch)
    property string actionError: ""
    property string actionRow: ""
    // The server last connected to, for the switch's up
    property string lastServer: ""

    readonly property bool canPick: present && upArgv.includes("{server}")
    readonly property bool busy: actionJob.busy
    readonly property bool connected: data !== null && data.connected && state !== "missing"
    readonly property bool connecting: busy && action === "up" || data !== null && data.connecting

    readonly property var source: {
        const d = data;
        const current = d === null ? "" : d.server || d.location;
        const rows = (d?.servers ?? []).map(s => {
            const isCurrent = connected && s.name === current;
            const up = busy && action === "up" && actionServer === s.name;
            const failed = actionRow === s.name && actionError !== "";
            return {
                id: s.name,
                name: s.name,
                detail: failed ? actionError : up ? "Connecting…" : s.latency + (isCurrent ? (s.latency !== "" ? " · " : "") + "current" : ""),
                current: isCurrent,
                connecting: up,
                offline: false,
                error: failed,
                asks: [],
                wrong: false
            };
        });
        return {
            kind: kind,
            title: config.name ?? "VPN",
            status: state,
            note: actionError !== "" && actionRow === "" ? actionError : note,
            noteBad: actionError !== "" && actionRow === "" || state === "missing",
            hint: "",
            connected: connected,
            connecting: connecting,
            busy: busy,
            canToggle: present && upArgv.length > 0 && downArgv.length > 0 && state !== "missing",
            canPick: canPick && state !== "missing",
            rowButtons: false,
            subtitle: connected ? d.location || d.text : rows.length > 0 && canPick ? "Pick a server to connect" : "",
            listTitle: "Servers",
            rows: rows,
            emptyText: "",
            killSwitch: killArgv.length > 0 && d !== null && d.killSwitch !== null ? d.killSwitch : null,
            canLogin: false,
            loginText: ""
        };
    }

    function refresh(): void {
        if (polling)
            statusJob.run();
    }

    function toggle(on: bool): void {
        if (on)
            act("up", upArgv, root.data?.server || root.data?.location || lastServer, "", "");
        else
            act("down", downArgv, "", "", "");
    }

    function pick(id: string): void {
        if (canPick)
            act("up", upArgv, id, id, "");
    }

    // A server row's disconnect: the down command
    function drop(id: string): void {
        act("down", downArgv, "", "", "");
    }

    // Asks nothing
    function answer(id: string, values: var): void {
    }

    function cancelAsk(): void {
    }

    function setKillSwitch(on: bool): void {
        act("killSwitch", killArgv, "", "", on ? "on" : "off");
    }

    // Runs one action (one at a time: one while another runs is dropped);
    // `server` and `turn` fill {server} and {state}, "" leaves them out
    function act(name: string, template: var, server: string, row: string, turn: string): void {
        if (!shown || actionJob.busy || template.length === 0)
            return;
        const argv = WaybarJson.argv(template, {
            server: server !== "" ? server : null,
            state: turn !== "" ? turn : null
        });
        if (argv.length === 0)
            return;
        action = name;
        actionServer = server;
        actionRow = row;
        actionError = "";
        actionJob.command = ["timeout", "30"].concat(argv);
        actionJob.run();
    }

    // What a failed run says on screen; logs its kind and exit code only
    function failure(what: string, argv: var, code: int): string {
        const kind = code === -1 ? "not started" : code === 124 ? "timed out" : code === 126 || code === 127 ? "not found" : "failed";
        Log.warnOnce("vpn", `command ${what} ${code}`, `the command source's ${what} command ${kind} (exit ${code})`);
        if (code === -1)
            return "Command not found: timeout";
        if (code === 126 || code === 127)
            return "Command not found: " + (argv[0] ?? "");
        if (code === 124)
            return "Timed out";
        return `Command failed (exit ${code})`;
    }

    function took(line: string): void {
        const d = WaybarJson.parse(line);
        if (d === null) {
            Log.warnOnce("vpn", "command status json", "the command source's status line is no JSON object");
            state = "unknown";
            note = "No status";
            return;
        }
        data = d;
        state = "ready";
        note = "";
        if (d.connected && (d.server || d.location))
            lastServer = d.server || d.location;
    }

    // Listed without a status command: says what is missing
    function reset(): void {
        state = shown && !present ? "missing" : "probing";
        note = shown && !present ? "Set vpn.command.status" : "";
    }

    onShownChanged: reset()
    onPresentChanged: reset()

    Timer {
        interval: Math.max(1, root.interval) * 1000
        repeat: true
        triggeredOnStart: true
        running: root.polling
        onTriggered: statusJob.run()
    }

    Job {
        id: statusJob

        command: ["timeout", "10"].concat(root.statusArgv)
        onFinished: (code, out, err) => {
            if (!root.polling)
                return;
            if (code === 0) {
                root.took(WaybarJson.lastLine(out));
                return;
            }
            const text = root.failure("status", root.statusArgv, code);
            root.state = code === -1 || code === 126 || code === 127 ? "missing" : "unknown";
            root.note = root.state === "missing" ? text : "No status";
        }
    }

    Supervised {
        command: root.statusArgv
        wanted: root.continuous
        backoff: [1000, 5000, 30000]
        resetAfter: 60000
        onLine: text => {
            if (text.trim() !== "")
                root.took(text.trim());
        }
        onFailedStart: {
            Log.warnOnce("vpn", "command status start", "the command source's status command could not be started");
            root.state = "missing";
            root.note = "Command not found: " + (root.statusArgv[0] ?? "");
        }
        onCrashed: failures => {
            Log.warnOnce("vpn", "command status ended", "the command source's continuous status command ended; restarting");
            root.state = "unknown";
            root.note = "No status";
        }
    }

    Job {
        id: actionJob

        onFinished: (code, out, err) => {
            const name = root.action;
            if (code !== 0) {
                root.actionError = root.failure(name, actionJob.command.slice(2), code);
            } else if (name === "up" && root.actionServer !== "") {
                root.lastServer = root.actionServer;
            }
            root.action = "";
            root.refresh();
        }
    }
}
