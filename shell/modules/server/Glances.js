// The Server panel's Glances source: its REST API, version 4 or 5 (the
// first read tries /api/5, a 404 there switches to /api/4 for good). Not
// tested against a live Glances.
.pragma library

function requests(src, memo) {
    const v = memo?.version ?? 5;
    return ["quicklook", "fs", "uptime", "load"].map(k => ({
                key: k,
                path: `/api/${v}/${k}`
            }));
}

// A failed read worth trying again at once: the memo for that, or null
function retry(failure, memo) {
    return failure.note === "HTTP 404" && (memo?.version ?? 5) === 5 ? Object.assign({}, memo, {
        version: 4
    }) : null;
}

// Uptime: seconds, or Glances 4's text ("3 days, 4:05:06", "4:05:06")
function seconds(v) {
    if (typeof v === "number")
        return v;
    const m = /^(?:(\d+) days?, )?(\d+):(\d\d):(\d\d)/.exec(String(v ?? "").trim());
    return m ? Number(m[1] ?? 0) * 86400 + Number(m[2]) * 3600 + Number(m[3]) * 60 + Number(m[4]) : -1;
}

function parse(src, answers, memo) {
    const json = t => {
        try {
            return JSON.parse(t);
        } catch (e) {
            return null;
        }
    };
    const q = json(answers.quicklook) ?? {};
    const fs = json(answers.fs);
    const load = json(answers.load) ?? {};
    const mount = src.mount ?? "/";
    const disk = Array.isArray(fs) ? fs.find(f => f?.mnt_point === mount)?.percent : undefined;
    const num = v => typeof v === "number" && isFinite(v) ? v : -1;
    const result = {
        state: "ok",
        note: "",
        cpu: num(q.cpu) < 0 ? -1 : Math.round(q.cpu),
        mem: num(q.mem) < 0 ? -1 : Math.round(q.mem),
        disk: num(disk) < 0 ? -1 : Math.round(disk),
        uptime: Math.floor(seconds(json(answers.uptime))),
        load: num(load.min1),
        services: []
    };
    if (["cpu", "mem", "disk", "uptime", "load"].every(k => result[k] < 0)) {
        result.state = "nodata";
        result.note = "No Glances data";
    }
    return { result: result, memo: memo };
}
