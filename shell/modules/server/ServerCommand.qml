import QtQuick
import Quickshell

import qs.lib

import "ServerModel.js" as ServerModel

// The Server panel's command source: the user's `command` (argv) under
// coreutils' `timeout 20`; its last non-empty stdout line is a JSON object
// { reachable, uptime (s), cpu, mem, disk (%), load, services: [{ name,
// running | state }] }. What it prints is never logged (only how it failed
// and its exit code). poll() runs it and emits `read` with the result
// ({ name, state, note, uptime, cpu, mem, disk, load, services }).
Scope {
    id: root

    // The source (ServerModel.normalize): command
    required property var src
    readonly property var argv: src.command ?? []

    signal read(result: var)

    function poll(): void {
        if (!job.busy)
            job.run();
    }

    function failed(state: string, note: string, key: string): void {
        Log.warnOnce("server", `command ${key}`, `the status command of "${src.name}": ${note}`);
        read({
            name: src.name,
            state: state,
            note: note
        });
    }

    Job {
        id: job

        command: ["timeout", "20"].concat(root.argv)
        onFinished: (code, out, err) => {
            if (code === -1)
                return root.failed("missing", "Command not found: timeout", "timeout");
            if (code === 126 || code === 127)
                return root.failed("missing", `Command not found: ${root.argv[0]}`, "missing");
            if (code === 124)
                return root.failed("error", "Timed out", "124");
            if (code !== 0)
                return root.failed("error", `Status command failed (exit ${code})`, String(code));
            const line = out.split("\n").filter(l => l.trim() !== "").pop() ?? "";
            const j = ServerModel.commandJson(line);
            if (j === null)
                return root.failed("error", "No JSON", "json");
            root.read(Object.assign({
                name: root.src.name,
                state: j.reachable ? "ok" : "down",
                note: ""
            }, j));
        }
    }
}
