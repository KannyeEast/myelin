// The Server panel's Prometheus source: instant queries against
// {url}/api/v1/query. Every query holds SEL where the source's `selector`
// goes (the default queries in every metric's braces; the user's own
// `queries` too, when they want it).
.pragma library

var queries = {
    up: 'up{SEL}',
    cpu: '100 * (1 - avg(rate(node_cpu_seconds_total{mode="idle",SEL}[5m])))',
    mem: '100 * (1 - node_memory_MemAvailable_bytes{SEL} / node_memory_MemTotal_bytes{SEL})',
    disk: '100 * (1 - node_filesystem_avail_bytes{mountpoint="/",SEL} / node_filesystem_size_bytes{mountpoint="/",SEL})',
    uptime: 'node_time_seconds{SEL} - node_boot_time_seconds{SEL}',
    load: 'node_load1{SEL}'
};

function query(q, selector) {
    return q.replace(/SEL/g, selector);
}

// The requests of one read: [{ key, path }] (metric names, then "svc:<i>")
function requests(src, memo) {
    const sel = typeof src.selector === "string" ? src.selector : 'job="node"';
    const own = src.queries ?? {};
    const out = Object.keys(queries).map(k => ({
                key: k,
                path: "/api/v1/query?query=" + encodeURIComponent(query(own[k] ?? queries[k], sel))
            }));
    (src.services ?? []).forEach((s, i) => out.push({
                key: "svc:" + i,
                path: "/api/v1/query?query=" + encodeURIComponent(query(s.query, sel))
            }));
    return out;
}

// One answer's text -> { value } (-1: an empty result), or { error }
function value(text) {
    let o;
    try {
        o = JSON.parse(text);
    } catch (e) {
        return { error: "No JSON" };
    }
    if (o?.status === "error")
        return { error: String(o.errorType ?? "error") };
    const r = o?.data?.result;
    if (!Array.isArray(r))
        return { error: "No JSON" };
    if (r.length === 0)
        return { value: -1 };
    const v = parseFloat(o.data.resultType === "scalar" ? r[1] : r[0]?.value?.[1]);
    return { value: isNaN(v) ? -1 : v };
}

// The answers ({ key: text }) -> { result, memo }
function parse(src, answers, memo) {
    const v = {};
    for (const k of Object.keys(answers)) {
        const a = value(answers[k]);
        if (a.error !== undefined)
            return { result: { state: "error", note: a.error }, memo: memo };
        v[k] = a.value;
    }
    const services = (src.services ?? []).map((s, i) => ({
                name: s.name,
                state: v["svc:" + i] < 0 ? "unknown" : v["svc:" + i] >= 1 ? "up" : "down"
            }));
    const metrics = ["uptime", "cpu", "mem", "disk", "load"];
    const result = {
        state: "ok",
        note: "",
        services: services
    };
    for (const m of metrics)
        result[m] = v[m] < 0 ? -1 : m === "load" ? v[m] : m === "uptime" ? Math.floor(v[m]) : Math.round(v[m]);
    if (v.up === 0) {
        result.state = "down";
        result.note = "target down";
    } else if (v.up < 0 && metrics.every(m => result[m] < 0) && services.every(s => s.state === "unknown")) {
        result.state = "nodata";
        result.note = "Queries returned nothing (selector?)";
    }
    return { result: result, memo: memo };
}
