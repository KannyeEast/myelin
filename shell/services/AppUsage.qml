import QtQuick
import Quickshell
import Quickshell.Io

// How often each app was launched from the launcher, for its ranking (Apps).
// Kept in $XDG_STATE_HOME/myelin/launcher-usage.json (else
// ~/.local/state/myelin/): { version: 1, apps: { <desktop id>: { count,
// lastUsed (ms since the epoch), name } } }. The folder is made 0700 and the
// file 600 before the first read, like the notification files.
//
// Nothing is written before the file was read; a launch before that waits and
// is added afterwards. An empty or missing file is a fresh start. A file that
// is not valid JSON (or not this format) is never overwritten: counting goes
// on in memory and a warning says so.
Scope {
    id: root

    // Desktop ids the system has now; apps missing from it whose last launch is
    // more than 90 days ago are dropped when the file is saved. Empty (not
    // scanned yet): nothing is dropped.
    property var knownIds: []

    // { <id>: { count, lastUsed, name } }
    property var apps: ({})
    property bool ready: false
    // The file could not be read as usage counts: never written
    property bool broken: false
    // Launches before the file was read: { <id>: { count, lastUsed, name } }
    property var pending: ({})

    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/myelin"
    readonly property string path: stateDir + "/launcher-usage.json"
    readonly property real keepMs: 90 * 24 * 3600 * 1000

    // One launch of the app `id`
    function bump(id: string, name: string): void {
        if (id === "")
            return;
        if (!ready) {
            pending = add(pending, id, name, 1, Date.now());
            return;
        }
        apps = add(apps, id, name, 1, Date.now());
        saveTimer.restart();
    }

    // A copy of `table` with `n` more launches of `id`
    function add(table: var, id: string, name: string, n: int, when: real): var {
        const out = Object.assign({}, table);
        const old = out[id] ?? {
            count: 0,
            lastUsed: 0,
            name: name
        };
        out[id] = {
            count: old.count + n,
            lastUsed: Math.max(old.lastUsed, when),
            name: name || old.name
        };
        return out;
    }

    function save(): void {
        if (!ready || broken)
            return;
        const keep = {};
        const cutoff = Date.now() - keepMs;
        for (const id of Object.keys(apps)) {
            if (knownIds.length === 0 || knownIds.includes(id) || apps[id].lastUsed >= cutoff)
                keep[id] = apps[id];
        }
        apps = keep;
        file.setText(JSON.stringify({
            version: 1,
            apps: keep
        }));
    }

    // The file's text as usage counts: {} for an empty file, null when it
    // can't be read as such
    function parse(text: string): var {
        if (text.trim() === "")
            return {};
        let data;
        try {
            data = JSON.parse(text);
        } catch (e) {
            return null;
        }
        if (data === null || typeof data !== "object" || data.version !== 1 || data.apps === null || typeof data.apps !== "object" || Array.isArray(data.apps))
            return null;
        const out = {};
        for (const id of Object.keys(data.apps)) {
            const a = data.apps[id];
            if (a !== null && typeof a === "object" && Number.isFinite(a.count) && a.count > 0)
                out[id] = {
                    count: Math.floor(a.count),
                    lastUsed: Number.isFinite(a.lastUsed) ? a.lastUsed : 0,
                    name: typeof a.name === "string" ? a.name : ""
                };
        }
        return out;
    }

    function loaded(data: var): void {
        if (data === null) {
            broken = true;
            console.warn("launcher:", path, "is not a usage file; counting in memory only, the file stays as it is");
            data = {};
        }
        let merged = data;
        for (const id of Object.keys(pending))
            merged = add(merged, id, pending[id].name, pending[id].count, pending[id].lastUsed);
        apps = merged;
        const waiting = Object.keys(pending).length > 0;
        pending = {};
        ready = true;
        if (waiting)
            saveTimer.restart();
    }

    // The folder 0700 and an empty file 600 where missing, before FileView
    // reads it (it would create both with the umask's modes on the first write)
    Process {
        running: true
        command: ["sh", "-c", 'umask 077; mkdir -p "$1" && { [ -e "$2" ] || : > "$2"; }', "sh", root.stateDir, root.path]
        onExited: code => {
            if (code !== 0)
                console.warn("launcher: could not create", root.path);
            file.path = root.path;
        }
    }

    FileView {
        id: file

        // Only this shell writes it
        watchChanges: false
        printErrors: false
        onLoaded: root.loaded(root.parse(text()))
        onLoadFailed: root.loaded({})
    }

    // Saves on the next turn of the event loop
    Timer {
        id: saveTimer

        interval: 0
        onTriggered: root.save()
    }
}
