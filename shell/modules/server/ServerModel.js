// The Server panel's model, for Server.qml and its gallery fixture: the
// sources as settings give them, the servers they add up to, the line under
// a server's name.
.pragma library

// Seconds between reads while the panel shows, per kind
var intervals = {
    local: 5,
    command: 30,
    prometheus: 15,
    node: 10,
    glances: 5,
    kuma: 60
};

// A URL's host, lower case ("[::1]" with its brackets), "" for none
function hostOf(url) {
    const m = /^[a-z]+:\/\/(\[[^\]]*\]|[^/:?#]*)/i.exec(url ?? "");
    return m ? m[1].toLowerCase() : "";
}

// `text` parsed as JSON, null when it isn't
function json(text) {
    try {
        return JSON.parse(text);
    } catch (e) {
        return null;
    }
}

// A source's name when it has none: the URL's host for a URL, else by kind
// (local: "" until the host name is read)
function defaultName(s) {
    const host = typeof s.url === "string" ? hostOf(s.url) : "";
    return host !== "" ? host : s.kind === "command" ? "server" : "";
}

// server.sources (valid) -> [{ id, kind, name, interval, ... }]: the
// settings' fields plus an id (its place) and the defaults
function normalize(list) {
    return (Array.isArray(list) ? list : []).map((s, i) => Object.assign({}, s, {
                id: i,
                name: typeof s.name === "string" && s.name !== "" ? s.name : defaultName(s),
                interval: typeof s.interval === "number" ? s.interval : intervals[s.kind] ?? 30
            }));
}

var bad = ["down", "unreachable", "auth", "error", "missing"];

// The results of the sources (in their order; { name, kind, state, note,
// uptime, cpu, mem, disk, load, services, stale }) -> servers by name, in the
// order first seen: the numbers from the first source that has them, the
// services one after another (unknown from a source whose read failed); the
// state is the first source's, and every other source that failed adds a
// note ("Command: error").
function merge(results) {
    const out = [];
    for (const r of results) {
        if (!r)
            continue;
        let s = out.find(x => x.name === r.name);
        const failed = bad.includes(r.state);
        const services = (r.services ?? []).map(v => failed ? { name: v.name, state: "unknown" } : v);
        if (!s) {
            out.push(Object.assign({}, r, {
                services: services
            }));
            continue;
        }
        for (const k of ["uptime", "cpu", "mem", "disk", "load"]) {
            if (s[k] < 0 && r[k] >= 0)
                s[k] = r[k];
        }
        s.services = s.services.concat(services);
        if (failed || r.state === "loading") {
            const what = `${r.kind.charAt(0).toUpperCase()}${r.kind.slice(1)}: ${r.state === "loading" ? "checking…" : stateText(r.state)}`;
            s.note = s.note ? `${s.note} · ${what}` : what;
        }
        s.stale = s.stale || r.stale;
    }
    return out;
}

// The line under a server's name: the metrics asked for (server.metrics)
// it has, "Up 14d · CPU 22% · Disk 61%"; `uptimeText` is Format.uptimeText
function summary(s, metrics, uptimeText) {
    const parts = [];
    for (const m of metrics) {
        const v = s[m];
        if (typeof v !== "number" || v < 0)
            continue;
        parts.push(m === "uptime" ? `Up ${uptimeText(v)}` : m === "load" ? `Load ${v.toFixed(2)}` : `${m === "cpu" ? "CPU" : m === "mem" ? "Mem" : "Disk"} ${Math.round(v)}%`);
    }
    return parts.join(" · ");
}

// A state's word beside the name
function stateText(state) {
    return {
        ok: "reachable",
        down: "down",
        unreachable: "unreachable",
        auth: "access denied",
        error: "error",
        nodata: "no data",
        loading: "checking…",
        missing: "missing"
    }[state] ?? state;
}

// A server counts as down (the dock's icon in bad)
function isDown(s) {
    return bad.includes(s.state);
}

function anyDown(servers) {
    return servers.some(isDown);
}

// A service's state -> its word
function serviceText(state) {
    return {
        up: "running",
        down: "stopped",
        pending: "pending",
        maintenance: "maintenance",
        unknown: "unknown"
    }[state] ?? state;
}

// A status command's last line -> { reachable, uptime, cpu, mem, disk,
// load, services } (numbers -1 when missing), or null when it isn't a JSON
// object
function commandJson(line) {
    const o = json(line);
    if (o === null || typeof o !== "object" || Array.isArray(o))
        return null;
    const num = v => typeof v === "number" && isFinite(v) && v >= 0 ? v : -1;
    const services = Array.isArray(o.services) ? o.services.filter(v => v && typeof v.name === "string").map(v => ({
                name: v.name,
                state: ["up", "down", "pending", "maintenance", "unknown"].includes(v.state) ? v.state : typeof v.running === "boolean" ? (v.running ? "up" : "down") : "unknown"
            })) : [];
    return {
        reachable: o.reachable !== false,
        uptime: num(o.uptime),
        cpu: num(o.cpu),
        mem: num(o.mem),
        disk: num(o.disk),
        load: num(o.load),
        services: services
    };
}
