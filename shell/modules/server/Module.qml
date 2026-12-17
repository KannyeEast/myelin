// Server: the status of the user's servers and their services, read-only,
// as a panel with a dock icon. Off by default. Sources: this machine (local)
// and a status command of the user's.
import QtQuick

import qs.registry

ModuleSpec {
    name: "server"
    deps: ["coreutils", "systemd"]
    settings: [
        Key {
            key: "server.enable"
            value: false
            label: "Server"
            doc: "the Server panel and its dock icon, red while a server is down or can't be read. Off by "
                + "default."
        },
        Key {
            key: "server.sources"
            value: [{ kind: "local" }]
            each: s => {
                const fields = {
                    local: ["mount", "units", "user"],
                    command: ["command"]
                };
                if (typeof s.kind !== "string" || !fields[s.kind])
                    return "needs kind, one of \"local\", \"command\"";
                for (const k of Object.keys(s)) {
                    if (!["kind", "name", "interval"].concat(fields[s.kind]).includes(k))
                        return `unknown key ${k} for kind "${s.kind}"`;
                }
                if (s.name !== undefined && (typeof s.name !== "string" || s.name === ""))
                    return "name should be a non-empty string";
                if (s.interval !== undefined && (typeof s.interval !== "number" || s.interval < 1))
                    return "interval should be a number of seconds, at least 1";
                if (s.mount !== undefined && (typeof s.mount !== "string" || !s.mount.startsWith("/")))
                    return "mount should be an absolute path";
                if (s.units !== undefined && (!Array.isArray(s.units) || s.units.some(u => typeof u !== "string" || u === "" || u.startsWith("-"))))
                    return "units should be a list of unit names";
                if (s.user !== undefined && typeof s.user !== "boolean")
                    return "user should be true or false";
                if (s.kind === "command" && (!Array.isArray(s.command) || s.command.length === 0 || s.command.some(a => typeof a !== "string")))
                    return "needs command, a list of strings (the program and its arguments)";
                return "";
            }
            label: "Sources"
            doc: "where the panel reads its servers from, a list of objects with `kind` and optionally `name` "
                + "(the server it belongs to; sources with the same name add up to one server: the numbers "
                + "from the first that has them, the services of all) and `interval` (seconds between reads "
                + "while the panel shows). `{ \"kind\": \"local\" }`: this machine (named by its host name, "
                + "every 5 s): CPU, memory, uptime and load from /proc, the disk of `mount` (default `/`, "
                + "through `df`), and `units`, systemd units whose state shows as services (`user`: true for "
                + "the user's own). `{ \"kind\": \"command\", \"command\": [...] }`: a program of the user's "
                + "(argv, every 30 s, named \"server\") whose last line of output is a JSON object `{ "
                + "\"reachable\", \"uptime\" (seconds), \"cpu\", \"mem\", \"disk\" (%), \"load\", "
                + "\"services\": [{ \"name\", \"running\" }] }` (any field may be left out; a service may "
                + "give `state`: up, down, pending, maintenance or unknown instead of `running`); what it "
                + "prints is never logged, and a command reads its own secrets (its arguments show in the "
                + "process list). A bad item makes the whole list fall back to the default, with a warning."
        },
        Key {
            key: "server.metrics"
            value: ["uptime", "cpu", "disk"]
            element: "string"
            each: m => ["uptime", "cpu", "mem", "disk", "load"].includes(m) ? "" : `unknown metric "${m}" (one of "uptime", "cpu", "mem", "disk", "load")`
            whole: list => list.some((m, i) => list.indexOf(m) !== i) ? "names a metric twice" : ""
            label: "Numbers"
            doc: "the numbers in the line under a server's name, in this order: `\"uptime\"`, `\"cpu\"`, "
                + "`\"mem\"`, `\"disk\"` (%), `\"load\"` (the 1-minute load). One a source doesn't give is "
                + "left out."
        },
        Key {
            key: "server.background"
            value: 60
            min: 0
            integer: true
            unit: "s"
            label: "Read while closed"
            doc: "seconds between reads while the panel is closed (never more often than a source's "
                + "`interval`), so the dock icon turns red when a server goes down. `0`: read only while "
                + "the panel shows."
        }
    ]
    panels: [
        PanelSpec {
            name: "server"
            title: "Server"
            icon: "server"
            group: "connect"
            order: 30
            view: Qt.resolvedUrl("ServerView.qml")
        }
    ]
}
