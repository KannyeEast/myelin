import QtQuick
import Quickshell
import Quickshell.Io

// How recently and often each app was launched from the launcher, for its
// order (Apps): its frecency, launches that count half as much every
// launcher.frecency days. Kept in $XDG_STATE_HOME/myelin/launcher-usage.json
// (else ~/.local/state/myelin/): { version: 2, apps: { <desktop id>: { score,
// at, lastUsed, name } } }, where score is the frecency at the time `at` and
// lastUsed the last launch (both ms since the epoch). The folder is made 0700
// and the file 600 before the first read, like the notification files.
//
// A version 1 file ({ count, lastUsed } per app) is read as score = count at
// lastUsed and written back in the current version on the next save.
// Nothing is written before the file was read; a launch before that waits and
// is added afterwards. An empty or missing file is a fresh start. A file that
// is not valid JSON (or not one of these formats) is never overwritten:
// counting goes on in memory and a warning says so.
//
// Also the commands run from the launcher's command mode, for its Recent list:
// launcher-history.json in the same folder, { version: 1, commands: [...] },
// newest first, no duplicates, at most launcher.history (0: none kept, and the
// file is emptied; lowering it shortens the file at once). A command typed
// with a leading space is not kept (like a shell's ignorespace). The same
// rules: made 0700/600 before the first read, never written before it was
// read, never overwritten when it isn't such a file.
Scope {
    id: root

    // Desktop ids the system has now; apps missing from it whose last launch is
    // more than 90 days ago are dropped when the file is saved. Empty (not
    // scanned yet): nothing is dropped.
    property var knownIds: []

    // { <id>: { score, at, lastUsed, name } }
    property var apps: ({})
    property bool ready: false
    // The file could not be read as usage: never written
    property bool broken: false
    // Launches before the file was read, in the same form
    property var pending: ({})

    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/myelin"
    readonly property string path: stateDir + "/launcher-usage.json"
    readonly property real keepMs: 90 * 24 * 3600 * 1000

    // The commands run, newest first (the Recent list)
    property var commands: []
    property bool commandsReady: false
    // The history file could not be read as one: never written
    property bool commandsBroken: false
    // Run before the history file was read, newest first
    property var pendingCommands: []
    readonly property string historyPath: stateDir + "/launcher-history.json"
    readonly property int historyMax: Settings.launcher.history

    // An app's frecency at `now`: its score halved every launcher.frecency
    // days since `at`; 0 for an app never launched
    function value(app: var, now: real): real {
        if (!app)
            return 0;
        const halfLife = Settings.launcher.frecency * 24 * 3600 * 1000;
        return app.score * Math.pow(2, -Math.max(0, now - app.at) / halfLife);
    }

    // One launch of the app `id`
    function bump(id: string, name: string): void {
        if (id === "")
            return;
        const launch = {
            score: 1,
            at: Date.now(),
            lastUsed: Date.now(),
            name: name
        };
        if (!ready) {
            pending = add(pending, id, launch);
            return;
        }
        apps = add(apps, id, launch);
        saveTimer.restart();
    }

    // A copy of `table` with the newer usage `more` (a launch, or launches
    // before the file was read) added to the app `id`: the old score taken to
    // more's time and summed. `more` sets the time even where the old one lies
    // ahead (a clock that was set back), so new launches still count fully.
    function add(table: var, id: string, more: var): var {
        const out = Object.assign({}, table);
        const old = out[id];
        if (!old) {
            out[id] = more;
            return out;
        }
        out[id] = {
            score: value(old, more.at) + more.score,
            at: more.at,
            lastUsed: more.lastUsed,
            name: more.name || old.name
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
            version: 2,
            apps: keep
        }));
    }

    // The file's text as usage: {} for an empty file, null when it can't be
    // read as such. Version 1 counts become scores at their last launch.
    // Times ahead of now (a clock that was ahead) are taken as now, so they
    // neither hold off the prune nor outweigh new launches.
    function parse(text: string): var {
        if (text.trim() === "")
            return {};
        let data;
        try {
            data = JSON.parse(text);
        } catch (e) {
            return null;
        }
        if (data === null || typeof data !== "object" || (data.version !== 1 && data.version !== 2) || data.apps === null || typeof data.apps !== "object" || Array.isArray(data.apps))
            return null;
        const out = {};
        const now = Date.now();
        for (const id of Object.keys(data.apps)) {
            const a = data.apps[id];
            if (a === null || typeof a !== "object")
                continue;
            const lastUsed = Math.min(now, Number.isFinite(a.lastUsed) ? a.lastUsed : 0);
            const score = data.version === 1 ? a.count : a.score;
            if (Number.isFinite(score) && score > 0)
                out[id] = {
                    score: score,
                    at: data.version === 1 ? lastUsed : Number.isFinite(a.at) ? Math.min(now, a.at) : lastUsed,
                    lastUsed: lastUsed,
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
            merged = add(merged, id, pending[id]);
        apps = merged;
        const waiting = Object.keys(pending).length > 0;
        pending = {};
        ready = true;
        if (waiting)
            saveTimer.restart();
    }

    // A command run from the command mode (the text as typed): kept first
    // in the Recent list, an earlier copy dropped. Not with a leading space.
    // With launcher.history 0 the list stays empty, and FileView skips
    // writing text the file already got, so nothing is written.
    function remember(text: string): void {
        const cmd = text.trim();
        if (cmd === "" || text.startsWith(" "))
            return;
        if (!commandsReady) {
            pendingCommands = withFirst(pendingCommands, cmd);
            return;
        }
        commands = withFirst(commands, cmd).slice(0, historyMax);
        historySaveTimer.restart();
    }

    function withFirst(list: var, cmd: string): var {
        return [cmd].concat(list.filter(c => c !== cmd));
    }

    // The history file's text as commands: [] for an empty file, null when
    // it can't be read as such
    function parseHistory(text: string): var {
        if (text.trim() === "")
            return [];
        let data;
        try {
            data = JSON.parse(text);
        } catch (e) {
            return null;
        }
        if (data === null || typeof data !== "object" || data.version !== 1 || !Array.isArray(data.commands))
            return null;
        return data.commands.filter(c => typeof c === "string" && c.trim() !== "");
    }

    function historyLoaded(list: var): void {
        if (list === null) {
            commandsBroken = true;
            console.warn("launcher:", historyPath, "is not a command history; Recent is kept in memory only, the file stays as it is");
            list = [];
        }
        let merged = list.filter((c, i) => list.indexOf(c) === i);
        for (const cmd of pendingCommands.slice().reverse())
            merged = withFirst(merged, cmd);
        const kept = merged.slice(0, historyMax);
        const changed = kept.length !== list.length || kept.some((c, i) => c !== list[i]);
        commands = kept;
        pendingCommands = [];
        commandsReady = true;
        if (changed)
            historySaveTimer.restart();
    }

    function saveHistory(): void {
        if (!commandsReady || commandsBroken)
            return;
        historyFile.setText(JSON.stringify({
            version: 1,
            commands: commands
        }));
    }

    // launcher.history lowered (or 0): the list and the file shortened now
    onHistoryMaxChanged: {
        if (commandsReady && commands.length > historyMax) {
            commands = commands.slice(0, historyMax);
            historySaveTimer.restart();
        }
    }

    // The folder 0700 and empty files 600 where missing, before FileView
    // reads them (it would create both with the umask's modes on the first
    // write)
    Process {
        running: true
        command: ["sh", "-c", 'umask 077; mkdir -p "$1" || exit 1; for f in "$2" "$3"; do [ -e "$f" ] || : > "$f" || exit 1; done', "sh", root.stateDir, root.path, root.historyPath]
        onExited: code => {
            if (code !== 0)
                console.warn("launcher: could not create", root.path, "or", root.historyPath);
            file.path = root.path;
            historyFile.path = root.historyPath;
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

    FileView {
        id: historyFile

        watchChanges: false
        printErrors: false
        onLoaded: root.historyLoaded(root.parseHistory(text()))
        onLoadFailed: root.historyLoaded([])
    }

    // Saves on the next turn of the event loop
    Timer {
        id: saveTimer

        interval: 0
        onTriggered: root.save()
    }

    Timer {
        id: historySaveTimer

        interval: 0
        onTriggered: root.saveHistory()
    }
}
