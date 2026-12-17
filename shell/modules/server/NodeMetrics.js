// The Server panel's node source: node_exporter's /metrics text, only the
// metrics it shows read; CPU between two reads (the memo).
.pragma library

function requests(src, memo) {
    return [{ key: "metrics", path: "/metrics" }];
}

// A sample line -> { name, labels, value }, or null
function sample(line) {
    const m = /^([a-zA-Z_:][a-zA-Z0-9_:]*)(\{([^}]*)\})?\s+(\S+)/.exec(line);
    if (!m)
        return null;
    const labels = {};
    const re = /([a-zA-Z_][a-zA-Z0-9_]*)="((?:[^"\\]|\\.)*)"/g;
    let l;
    while ((l = re.exec(m[3] ?? "")) !== null)
        labels[l[1]] = l[2].replace(/\\(.)/g, (x, c) => c === "n" ? "\n" : c);
    return { name: m[1], labels: labels, value: parseFloat(m[4]) };
}

var wanted = ["node_cpu_seconds_total", "node_memory_MemAvailable_bytes", "node_memory_MemTotal_bytes", "node_filesystem_avail_bytes", "node_filesystem_size_bytes", "node_time_seconds", "node_boot_time_seconds", "node_load1"];

function parse(src, answers, memo) {
    const mount = src.mount ?? "/";
    const one = {};
    let busy = 0, total = 0, found = false;
    for (const line of (answers.metrics ?? "").split("\n")) {
        if (line === "" || line.startsWith("#") || !wanted.some(w => line.startsWith(w)))
            continue;
        const s = sample(line);
        if (!s || isNaN(s.value))
            continue;
        if (s.name === "node_cpu_seconds_total") {
            found = true;
            total += s.value;
            if (s.labels.mode !== "idle" && s.labels.mode !== "iowait")
                busy += s.value;
        } else if (s.name.startsWith("node_filesystem_")) {
            if (s.labels.mountpoint === mount)
                one[s.name] = s.value;
        } else {
            one[s.name] = s.value;
        }
    }
    const now = found ? { busy: busy, total: total } : null;
    const cpu = memo && now && now.total > memo.total ? Math.round(100 * (now.busy - memo.busy) / (now.total - memo.total)) : -1;
    const pct = (part, whole) => one[part] !== undefined && one[whole] > 0 ? Math.round(100 * (1 - one[part] / one[whole])) : -1;
    const result = {
        state: "ok",
        note: "",
        cpu: cpu,
        mem: pct("node_memory_MemAvailable_bytes", "node_memory_MemTotal_bytes"),
        disk: pct("node_filesystem_avail_bytes", "node_filesystem_size_bytes"),
        uptime: one.node_time_seconds !== undefined && one.node_boot_time_seconds !== undefined ? Math.floor(one.node_time_seconds - one.node_boot_time_seconds) : -1,
        load: one.node_load1 ?? -1,
        services: []
    };
    if (!found && Object.keys(one).length === 0) {
        result.state = "nodata";
        result.note = "No node metrics";
    }
    return { result: result, memo: now };
}
