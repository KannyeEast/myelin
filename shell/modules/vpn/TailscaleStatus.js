// The VPN panel's Tailscale source (VpnTailscale.qml): `tailscale status
// --json` read defensively (its format isn't stable), the exit nodes as
// rows and what a failed tailscale run means.
.pragma library
.import "../../lib/Exit.js" as Exit

// The id of the "No exit node" row (an exit node's id is its first
// Tailscale IP)
var noExitNode = "none";

// status --json text -> the object, or null
function parse(text) {
    try {
        const s = JSON.parse(text);
        return s !== null && typeof s === "object" && !Array.isArray(s) ? s : null;
    } catch (e) {
        return null;
    }
}

// The backend's state as the panel's status: "ready" (Running, Starting,
// Stopped), "login" (NeedsLogin), "approval" (NeedsMachineAuth),
// "unknown" (NoState or anything else)
function state(s) {
    switch (s?.BackendState) {
    case "Running":
    case "Starting":
    case "Stopped":
        return "ready";
    case "NeedsLogin":
        return "login";
    case "NeedsMachineAuth":
        return "approval";
    }
    return "unknown";
}

function peers(s) {
    const p = s?.Peer;
    return p !== null && typeof p === "object" ? Object.values(p).filter(x => x !== null && typeof x === "object") : [];
}

function ip(peer) {
    return Array.isArray(peer.TailscaleIPs) && typeof peer.TailscaleIPs[0] === "string" ? peer.TailscaleIPs[0] : "";
}

function str(v) {
    return typeof v === "string" ? v : "";
}

function located(peer) {
    return str(peer.Location?.City) !== "" || str(peer.Location?.CountryCode) !== "";
}

// The exit node in use: its peer, or null
function current(s) {
    const id = str(s?.ExitNodeStatus?.ID);
    return peers(s).find(p => p.ExitNode === true || id !== "" && p.ID === id) ?? null;
}

// The exit nodes as rows ({ id, name, detail, current, offline, ... }):
// "No exit node" first, the tailnet's own nodes (no location) by host
// name, then the located ones (Mullvad's) by `mode`: "city" one row per
// city (the node in use there, else the online one of highest Priority),
// "all" every node, "own" none.
function exitNodes(s, mode) {
    const cur = current(s);
    const options = peers(s).filter(p => p.ExitNodeOption === true && ip(p) !== "");
    const row = (p, name, detail) => ({
            id: ip(p),
            name: name,
            detail: p.Online === false ? "offline" : detail,
            current: p === cur,
            connecting: false,
            offline: p.Online === false,
            error: false,
            asks: [],
            wrong: false
        });
    const host = p => str(p.HostName) || str(p.DNSName).split(".")[0] || ip(p);
    const own = options.filter(p => !located(p)).sort((a, b) => host(a).localeCompare(host(b))).map(p => row(p, host(p), ""));
    let away = [];
    const loc = options.filter(located);
    const country = p => str(p.Location.Country) || str(p.Location.CountryCode);
    const city = p => str(p.Location.City) || country(p);
    const order = (a, b) => country(a).localeCompare(country(b)) || city(a).localeCompare(city(b));
    if (mode === "all") {
        away = loc.sort((a, b) => order(a, b) || host(a).localeCompare(host(b))).map(p => row(p, `${city(p)} (${host(p)})`, country(p)));
    } else if (mode !== "own") {
        const groups = new Map();
        for (const p of loc) {
            const key = `${str(p.Location.CountryCode)}/${city(p)}`;
            if (!groups.has(key))
                groups.set(key, []);
            groups.get(key).push(p);
        }
        const best = g => g.find(p => p === cur) ?? g.filter(p => p.Online !== false).sort((a, b) => (Number(b.Location.Priority) || 0) - (Number(a.Location.Priority) || 0))[0] ?? g[0];
        away = [...groups.values()].map(best).sort(order).map(p => row(p, city(p), country(p)));
    }
    if (own.length === 0 && away.length === 0)
        return [];
    return [row({
            TailscaleIPs: [noExitNode]
        }, "No exit node", "")].map(r => Object.assign(r, {
            current: cur === null
        })).concat(own, away);
}

// The line under the title while connected: the exit node's city, else
// the tailnet's name
function subtitle(s) {
    const cur = current(s);
    if (cur !== null && str(cur.Location?.City) !== "")
        return cur.Location.City;
    return str(s?.CurrentTailnet?.Name);
}

// What a failed tailscale run means: { kind, text }. kind: "missing",
// "daemon", "denied", "flags" (`up` would need the user's flags), "timeout",
// "failed".
function failure(code, err) {
    if (Exit.kind(code) === "missing")
        return { kind: "missing", text: Exit.missingText(code, "tailscale") };
    if (/failed to connect to local tailscaled/.test(err))
        return { kind: "daemon", text: "tailscaled isn't running" };
    if (/Access denied|prefs write access denied/.test(err))
        return { kind: "denied", text: "Not allowed to change Tailscale" };
    if (/requires mentioning all\s+non-default flags/.test(err))
        return { kind: "flags", text: "Run tailscale up in a terminal" };
    if (Exit.kind(code) === "timeout")
        return { kind: "timeout", text: "Timed out" };
    return { kind: "failed", text: `tailscale failed (exit ${code})` };
}

// A login link the panel opens: https only
function loginUrl(s) {
    const u = str(s?.AuthURL);
    return /^https:\/\/[^\s]+$/.test(u) ? u : "";
}
