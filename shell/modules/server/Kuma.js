// The Server panel's Uptime Kuma source: a public status page's monitors
// as services ({url}/api/status-page/<slug> for their names, again every
// 10th read; /api/status-page/heartbeat/<slug> for their state, the newest
// heartbeat of each: 0 down, 1 up, 2 pending, 3 maintenance). Not tested
// against a live Uptime Kuma.
.pragma library

function requests(src, memo) {
    const slug = encodeURIComponent(src.slug);
    const out = [{ key: "beats", path: `/api/status-page/heartbeat/${slug}` }];
    if (!memo?.names || (memo.reads ?? 0) % 10 === 0)
        out.unshift({ key: "page", path: `/api/status-page/${slug}` });
    return out;
}

var states = ["down", "up", "pending", "maintenance"];

function parse(src, answers, memo) {
    const json = t => {
        try {
            return JSON.parse(t);
        } catch (e) {
            return null;
        }
    };
    let names = memo?.names ?? null;
    if (answers.page !== undefined) {
        const page = json(answers.page);
        if (page && Array.isArray(page.publicGroupList)) {
            names = [];
            for (const g of page.publicGroupList) {
                for (const m of g?.monitorList ?? []) {
                    if (m && m.id !== undefined && typeof m.name === "string")
                        names.push({ id: String(m.id), name: m.name });
                }
            }
        }
    }
    const next = { names: names, reads: (memo?.reads ?? 0) + 1 };
    const beats = json(answers.beats)?.heartbeatList;
    if (names === null || !beats || typeof beats !== "object")
        return { result: { state: "error", note: "Not a status page" }, memo: next };
    const services = names.map(n => {
        const list = Array.isArray(beats[n.id]) ? beats[n.id] : [];
        // The newest by time (the order isn't relied on)
        const last = list.reduce((a, b) => a === null || String(b?.time ?? "") > String(a?.time ?? "") ? b : a, null);
        return { name: n.name, state: states[last?.status] ?? "unknown" };
    });
    return {
        result: { state: "ok", note: "", uptime: -1, cpu: -1, mem: -1, disk: -1, load: -1, services: services },
        memo: next
    };
}
