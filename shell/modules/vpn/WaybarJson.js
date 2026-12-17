// The VPN command backend's formats (VpnCommand.qml): a status line in
// waybar's custom-module JSON and the argv templates of vpn.command.*.
.pragma library

// One line of the status command: waybar's { text, alt, tooltip, class,
// percentage } plus the optional connected, location, server, servers
// [{ name, latency }] and killSwitch. null when the line is no JSON object.
// connected: the `connected` boolean, else "connected" as the class (or one
// of the classes) or the alt; connecting likewise from "connecting".
function parse(line) {
    let o;
    try {
        o = JSON.parse(line);
    } catch (e) {
        return null;
    }
    if (o === null || typeof o !== "object" || Array.isArray(o))
        return null;
    const text = v => typeof v === "string" ? v : "";
    const classes = Array.isArray(o["class"]) ? o["class"].filter(c => typeof c === "string") : [text(o["class"])];
    const says = word => classes.includes(word) || o.alt === word;
    const servers = Array.isArray(o.servers) ? o.servers.filter(s => s !== null && typeof s === "object" && text(s.name) !== "").map(s => ({
                name: s.name,
                latency: latency(s.latency)
            })) : [];
    return {
        connected: typeof o.connected === "boolean" ? o.connected : says("connected"),
        connecting: says("connecting"),
        text: text(o.text),
        location: text(o.location),
        server: text(o.server),
        servers: servers,
        killSwitch: typeof o.killSwitch === "boolean" ? o.killSwitch : null
    };
}

// A server's latency as the panel writes it: a number in ms -> "12 ms", a
// text as it is, else ""
function latency(v) {
    if (typeof v === "number" && isFinite(v))
        return Math.round(v) + " ms";
    return typeof v === "string" ? v : "";
}

// The last non-empty line of a command's output
function lastLine(out) {
    const lines = out.split("\n").map(l => l.trim()).filter(l => l !== "");
    return lines.length > 0 ? lines[lines.length - 1] : "";
}

// An argv template with its placeholders filled: an element that is exactly
// "{name}" for a name in `vars` becomes that value (one element, whatever it
// holds), or is left out when the value is null or undefined; a placeholder
// inside a longer element stays as written
function argv(template, vars) {
    const out = [];
    for (const el of template) {
        const m = /^\{([A-Za-z]+)\}$/.exec(el);
        if (m === null || !(m[1] in vars)) {
            out.push(el);
            continue;
        }
        const v = vars[m[1]];
        if (v !== null && v !== undefined)
            out.push(String(v));
    }
    return out;
}
