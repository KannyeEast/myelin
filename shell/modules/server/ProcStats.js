// The Server panel's local source (ServerLocal.qml): /proc's numbers and
// what df and systemctl print.
.pragma library

// /proc/stat's first line -> { busy, total } (jiffies), or null
function cpuTimes(text) {
    const line = text.split("\n").find(l => l.startsWith("cpu "));
    if (!line)
        return null;
    const f = line.trim().split(/\s+/).slice(1).map(Number);
    if (f.length < 4 || f.some(isNaN))
        return null;
    // user nice system idle iowait irq softirq steal (guest is in user)
    const idle = f[3] + (f[4] || 0);
    const total = f.slice(0, 8).reduce((a, b) => a + b, 0);
    return { busy: total - idle, total: total };
}

// CPU use in % between two cpuTimes, -1 without both
function cpuPercent(before, now) {
    if (!before || !now || now.total <= before.total)
        return -1;
    return Math.round(100 * (now.busy - before.busy) / (now.total - before.total));
}

// /proc/meminfo -> memory in use in %, -1 without the fields
function memPercent(text) {
    const kb = name => {
        const m = new RegExp(`^${name}:\\s+(\\d+)`, "m").exec(text);
        return m ? Number(m[1]) : -1;
    };
    const total = kb("MemTotal");
    const avail = kb("MemAvailable");
    return total > 0 && avail >= 0 ? Math.round(100 * (total - avail) / total) : -1;
}

// /proc/uptime -> seconds, -1
function uptime(text) {
    const v = parseFloat(text);
    return isNaN(v) ? -1 : v;
}

// /proc/loadavg -> the 1-minute load, -1
function load(text) {
    const v = parseFloat(text);
    return isNaN(v) ? -1 : v;
}

// `df -P -B1 <mount>` -> the disk in use in %, -1
function diskPercent(out) {
    const line = out.split("\n").filter(l => l.trim() !== "")[1];
    if (!line)
        return -1;
    const f = line.trim().split(/\s+/);
    const used = Number(f[2]);
    const avail = Number(f[3]);
    return isNaN(used) || isNaN(avail) || used + avail <= 0 ? -1 : Math.round(100 * used / (used + avail));
}

// `systemctl is-active <units…>` (one word per unit, in order) -> services:
// active up, activating/reloading pending, anything else down
function services(units, out) {
    const words = out.split("\n").map(l => l.trim()).filter(l => l !== "");
    return units.map((u, i) => ({
            name: u,
            state: words[i] === "active" ? "up" : words[i] === "activating" || words[i] === "reloading" ? "pending" : words[i] === undefined ? "unknown" : "down"
        }));
}
