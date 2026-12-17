// What the VPN panel derives from its sources (Vpn.qml and its gallery
// fixture alike): the title, the subtitle and whether any is connected.
.pragma library

// What the panel looks for with vpn.sources empty (its empty state's reason)
var findable = "NetworkManager VPN profiles or a status command (vpn.command.status)";

function connected(sources) {
    return sources.some(s => s.connected);
}

function connecting(sources) {
    return sources.some(s => s.connecting);
}

function title(sources) {
    return connected(sources) ? "VPN connected" : "VPN disconnected";
}

// The connected sources' subtitles joined; while none is: "Connecting…"
// while one connects, else the one source's own line ("" for several)
function subtitle(sources) {
    const on = sources.filter(s => s.connected).map(s => s.subtitle).filter(t => t !== "");
    if (on.length > 0)
        return on.join(" · ");
    if (connecting(sources))
        return "Connecting…";
    return sources.length === 1 ? sources[0].subtitle : "";
}

// A source's row by id, or null
function row(sources, kind, id) {
    const s = sources.find(x => x.kind === kind);
    return s ? s.rows.find(r => r.id === id) ?? null : null;
}
