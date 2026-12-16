.pragma library

// The power panel's actions. power.actions picks them and their order
// (pick); Power (and the gallery's Power) hand the result to the view.
// A new action also goes into power.actions' default (Module.qml): a
// manifest can't import this file.
const all = [
    { id: "awake", label: "Awake", danger: false },
    { id: "lock", label: "Lock", danger: false },
    { id: "sleep", label: "Sleep", danger: false },
    { id: "restart", label: "Restart", danger: false },
    { id: "shutdown", label: "Shut down", danger: true },
    { id: "logout", label: "Log out", danger: false }
];

// The actions `ids` (power.actions) names, in its order. An id no action
// has is left out, with a warning once per id through `log` (qs.lib's Log;
// this library can't import it).
function pick(ids, log) {
    const out = [];
    for (const id of ids) {
        const a = all.find(x => x.id === id);
        if (a !== undefined)
            out.push(a);
        else
            log.warnOnce("power", id, `unknown name "${id}" in power.actions, left out (known: ${all.map(x => x.id).join(", ")})`);
    }
    return out;
}
