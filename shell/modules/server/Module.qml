// Server: the status of the user's servers and their services, read-only,
// as a panel with a dock icon. Off by default. Sources: this machine (local),
// Prometheus, node_exporter, Glances, Uptime Kuma and a status command of the
// user's.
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
                const http = ["url", "user", "passwordFile", "tokenFile"];
                const fields = {
                    local: ["mount", "units", "user"],
                    command: ["command"],
                    prometheus: http.concat(["selector", "services", "queries"]),
                    node: http.concat(["mount"]),
                    glances: http.concat(["mount"]),
                    kuma: http.concat(["slug"])
                };
                if (typeof s.kind !== "string" || !fields[s.kind])
                    return "needs kind, one of \"local\", \"prometheus\", \"node\", \"glances\", \"kuma\", \"command\"";
                for (const k of Object.keys(s)) {
                    if (["password", "token", "apiKey", "bearer"].includes(k))
                        return `${k}: put it in a file: passwordFile/tokenFile`;
                    if (!["kind", "name", "interval"].concat(fields[s.kind]).includes(k))
                        return `unknown key ${k} for kind "${s.kind}"`;
                }
                if (fields[s.kind].includes("url")) {
                    const m = typeof s.url === "string" ? /^(https?):\/\/([^/?#]*)/.exec(s.url) : null;
                    if (!m || m[2] === "")
                        return "needs url, http:// or https://";
                    if (m[2].includes("@"))
                        return "url: no user or password in it (user, passwordFile)";
                    const host = m[2].replace(/:\d+$/, "").toLowerCase();
                    const auth = s.passwordFile !== undefined || s.tokenFile !== undefined;
                    if (auth && m[1] === "http" && !["localhost", "127.0.0.1", "[::1]"].includes(host))
                        return "passwordFile/tokenFile need an https:// url (or a loopback one)";
                    if (s.user !== undefined && (typeof s.user !== "string" || s.passwordFile === undefined))
                        return "user needs passwordFile";
                    if (s.passwordFile !== undefined && s.tokenFile !== undefined)
                        return "passwordFile or tokenFile, not both";
                    for (const f of ["passwordFile", "tokenFile"]) {
                        if (s[f] !== undefined && (typeof s[f] !== "string" || !(s[f].startsWith("/") || s[f].startsWith("~/"))))
                            return `${f} should be an absolute path or start with ~/`;
                    }
                }
                if (s.kind === "kuma" && (typeof s.slug !== "string" || !/^[A-Za-z0-9_-]+$/.test(s.slug)))
                    return "needs slug, the status page's name in its URL";
                if (s.selector !== undefined && typeof s.selector !== "string")
                    return "selector should be a string";
                if (s.services !== undefined && (!Array.isArray(s.services) || s.services.some(v => !v || typeof v.name !== "string" || typeof v.query !== "string" || Object.keys(v).some(k => !["name", "query"].includes(k)))))
                    return "services should be a list of { \"name\", \"query\" }";
                if (s.queries !== undefined && (s.queries === null || typeof s.queries !== "object" || Array.isArray(s.queries) || Object.keys(s.queries).some(k => !["up", "cpu", "mem", "disk", "uptime", "load"].includes(k) || typeof s.queries[k] !== "string")))
                    return "queries: strings for up, cpu, mem, disk, uptime, load";
                if (s.name !== undefined && (typeof s.name !== "string" || s.name === ""))
                    return "name should be a non-empty string";
                if (s.interval !== undefined && (typeof s.interval !== "number" || s.interval < 1))
                    return "interval should be a number of seconds, at least 1";
                if (s.mount !== undefined && (typeof s.mount !== "string" || !s.mount.startsWith("/")))
                    return "mount should be an absolute path";
                if (s.units !== undefined && (!Array.isArray(s.units) || s.units.some(u => typeof u !== "string" || u === "" || u.startsWith("-"))))
                    return "units should be a list of unit names";
                if (s.kind === "local" && s.user !== undefined && typeof s.user !== "boolean")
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
                + "the user's own). `{ \"kind\": \"prometheus\", \"url\": … }`: instant queries for "
                + "a node_exporter target (every 15 s): `selector` (default `job=\"node\"`) goes where "
                + "a query says SEL, `queries` replaces any of up, cpu, mem, disk, uptime, load (the "
                + "defaults: node_exporter's metrics), `services` lists `{ \"name\", \"query\" }` "
                + "(1 or more: running, 0: stopped). `{ \"kind\": \"node\", \"url\": … }`: a "
                + "node_exporter's /metrics itself (every 10 s; CPU from the second read on; `mount`, "
                + "default `/`). `{ \"kind\": \"glances\", \"url\": … }`: a Glances web server's "
                + "API, version 4 or 5 (every 5 s; `mount`). `{ \"kind\": \"kuma\", \"url\": …, "
                + "\"slug\": … }`: an Uptime Kuma status page's monitors as services (every 60 s). Glances "
                + "and Uptime Kuma are not tested against a live server. All four take `user` + "
                + "`passwordFile` (Basic) or `tokenFile` (Bearer): "
                + "files holding the secret, read at each request, never the secret itself; with them the "
                + "url must be https (or loopback), and an answer from another host (a redirect) stops "
                + "that source until its settings change. `{ \"kind\": \"command\", \"command\": [...] }`: a program of the user's "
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
            step: 10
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
