// The VPN panel's NetworkManager source (VpnNm.qml): nmcli's profile list
// and what a failed `connection up` or `down` means. nmcli runs with LC_ALL=C,
// so its messages are fixed English.
.pragma library
.import "../../lib/Exit.js" as Exit

// `nmcli -t -f NAME,UUID,TYPE,ACTIVE,DEVICE,STATE connection show` -> the
// VPN and WireGuard profiles: [{ name, uuid, type, active, state }] by name.
// `split` is Nmcli.fields (a terse line's fields, escapes undone).
function profiles(text, split) {
    const out = [];
    for (const line of text.split("\n")) {
        if (line.trim() === "")
            continue;
        const f = split(line);
        if (f.length < 6 || f[1] === "" || f[2] !== "vpn" && f[2] !== "wireguard")
            continue;
        out.push({
            name: f[0],
            uuid: f[1],
            type: f[2],
            active: f[3] === "yes",
            state: f[5]
        });
    }
    return out.sort((a, b) => a.name.localeCompare(b.name) || a.uuid.localeCompare(b.uuid));
}

// An entry id's label: its last segment, capitalised
// ("vpn.secrets.password" -> "Password")
function label(id) {
    const last = id.split(".").pop() || id;
    return last.charAt(0).toUpperCase() + last.slice(1).replace(/[-_]/g, " ");
}

// Entries an interactive login fills (OpenConnect's single sign-on and
// one-time codes): no field of the panel can answer them
function interactive(id) {
    return /cookie|gwcert|gateway|resolve|otp|token/i.test(id);
}

// What a failed nmcli run means: { kind, text, asks }. kind: "missing"
// (nmcli isn't there), "daemon" (NetworkManager isn't running), "polkit",
// "ask" (asks: the entries to type, [{ id, label }]), "wrong" (the secrets
// sent were refused), "sso", "timeout", "gone" (no such profile), "failed".
// `code`: the exit code (Exit.kind; 3: nmcli's own --wait ran out);
// `sent`: secrets went with it; `common` is Nmcli.commonError.
function failure(code, err, sent, common, errorLine) {
    const exit = Exit.kind(code);
    if (exit === "missing")
        return { kind: "missing", text: Exit.missingText(code, "nmcli"), asks: [] };
    const shared = common(code, err);
    if (shared !== "")
        return { kind: code === 8 ? "daemon" : "polkit", text: shared, asks: [] };
    if (code === 3 || exit === "timeout")
        return { kind: "timeout", text: "Timed out", asks: [] };
    if (code === 10)
        return { kind: "gone", text: "Profile not found", asks: [] };
    if (code === 5)
        return { kind: "failed", text: "Couldn't disconnect", asks: [] };
    if (code === 4) {
        const ids = [];
        const re = /password for '([^']+)' not given in 'passwd-file'/g;
        let m;
        while ((m = re.exec(err)) !== null) {
            if (!ids.includes(m[1]))
                ids.push(m[1]);
        }
        if (ids.some(interactive))
            return { kind: "sso", text: "Needs interactive login (use nm-applet)", asks: [] };
        const asks = ids.map(id => ({ id: id, label: label(id) }));
        const required = /Secrets were required/.test(err);
        if (sent && required && asks.length === 0)
            return { kind: "wrong", text: "Wrong password?", asks: [] };
        if (asks.length > 0)
            return { kind: "ask", text: "", asks: asks };
        if (required)
            return { kind: "ask", text: "", asks: [{ id: "vpn.secrets.password", label: "Password" }] };
    }
    return { kind: "failed", text: errorLine(err) || `nmcli failed (exit ${code})`, asks: [] };
}
