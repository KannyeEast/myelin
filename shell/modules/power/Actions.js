.pragma library

// The power panel's actions. power.actions picks them and their order
// (pick); Power (and the gallery's Power) hand the result to the view.
// `asks`: power.confirm asks before it runs (it can't be undone).
// A new action also goes into power.actions' default (Module.qml): a
// manifest can't import this file.
const all = [
    { id: "awake", label: "Awake", asks: false },
    { id: "lock", label: "Lock", asks: false },
    { id: "sleep", label: "Sleep", asks: false },
    { id: "restart", label: "Restart", asks: true },
    { id: "shutdown", label: "Shut down", asks: true },
    { id: "logout", label: "Log out", asks: true }
];

// The actions `ids` (power.actions) names, in its order. An id no action
// has is left out, and so is an id named again (the first place counts),
// each with a warning once per id through `log` (qs.lib's Log; this
// library can't import it).
function pick(ids, log) {
    const out = [];
    for (const id of ids) {
        const a = all.find(x => x.id === id);
        if (a === undefined)
            log.warnOnce("power", id, `unknown name "${id}" in power.actions, left out (known: ${all.map(x => x.id).join(", ")})`);
        else if (out.includes(a))
            log.warnOnce("power", "twice:" + id, `"${id}" named twice in power.actions, the later one left out`);
        else
            out.push(a);
    }
    return out;
}
