import QtQuick
import Quickshell
import Quickshell.Io

import qs.lib

import "../../lib/Exit.js" as Exit
import "ProcStats.js" as ProcStats

// The Server panel's local source: this machine's numbers from /proc (CPU
// between two reads, memory, uptime, load, the host name for the server's
// name), its disk from `df -P -B1 <mount>` and its `units` from `systemctl
// [--user] is-active`, each under coreutils' `timeout 5`. MYELIN_PROC
// replaces /proc (tests). poll() reads it all and emits `read` with the
// result ({ name, state, note, uptime, cpu, mem, disk, load, services }).
Scope {
    id: root

    // The source (ServerModel.normalize): mount, units, user
    required property var src
    readonly property string proc: Quickshell.env("MYELIN_PROC") || "/proc"
    readonly property var units: src.units ?? []
    property var before: null
    property var part: null
    property int waiting: 0

    signal read(result: var)

    function text(view: var): string {
        view.reload();
        return view.text() ?? "";
    }

    function poll(): void {
        if (waiting > 0)
            return;
        const now = ProcStats.cpuTimes(text(stat));
        part = {
            name: src.name !== "" ? src.name : text(hostname).trim() || "localhost",
            state: "ok",
            note: "",
            uptime: ProcStats.uptime(text(uptime)),
            cpu: ProcStats.cpuPercent(before, now),
            mem: ProcStats.memPercent(text(meminfo)),
            disk: -1,
            load: ProcStats.load(text(loadavg)),
            services: units.map(u => ({
                        name: u,
                        state: "unknown"
                    }))
        };
        before = now;
        waiting = units.length > 0 ? 2 : 1;
        df.run();
        if (units.length > 0)
            systemctl.run();
    }

    function done(): void {
        waiting--;
        if (waiting === 0)
            read(part);
    }

    function missing(code: int, tool: string): string {
        return Exit.kind(code) === "missing" ? Exit.missingText(code, tool) : "";
    }

    FileView {
        id: stat

        path: root.proc + "/stat"
        preload: false
        blockAllReads: true
        printErrors: false
    }

    FileView {
        id: meminfo

        path: root.proc + "/meminfo"
        preload: false
        blockAllReads: true
        printErrors: false
    }

    FileView {
        id: uptime

        path: root.proc + "/uptime"
        preload: false
        blockAllReads: true
        printErrors: false
    }

    FileView {
        id: loadavg

        path: root.proc + "/loadavg"
        preload: false
        blockAllReads: true
        printErrors: false
    }

    FileView {
        id: hostname

        path: root.proc + "/sys/kernel/hostname"
        preload: false
        blockAllReads: true
        printErrors: false
    }

    Job {
        id: df

        command: ["timeout", "5", "df", "-P", "-B1", root.src.mount ?? "/"]
        onFinished: (code, out, err) => {
            const gone = root.missing(code, "df");
            if (gone !== "") {
                root.part.state = "missing";
                root.part.note = gone;
                Log.warnOnce("server", "local df missing", `the local source's df: ${gone}`);
            } else if (code === 0) {
                root.part.disk = ProcStats.diskPercent(out);
            } else {
                Log.warnOnce("server", `local df ${code}`, `the local source's df failed (exit ${code})`);
            }
            root.done();
        }
    }

    Job {
        id: systemctl

        command: ["timeout", "5", "systemctl"].concat(root.src.user === true ? ["--user"] : []).concat(["is-active", "--"], root.units)
        onFinished: (code, out, err) => {
            const gone = root.missing(code, "systemctl");
            if (gone !== "") {
                if (root.part.note === "")
                    root.part.note = gone;
                Log.warnOnce("server", "local systemctl missing", `the local source's systemctl: ${gone}`);
            } else {
                // is-active exits 3 when a unit isn't active: its words count
                root.part.services = ProcStats.services(root.units, out);
            }
            root.done();
        }
    }
}
