pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

import qs.lib
import qs.services

import "Clip.js" as Clip

// Clipboard history: cliphist databases, filled by a watcher the shell runs
// itself (`wl-paste --watch`, one clipboard.sh run per copy). All
// cliphist calls go through that script (umask 077, the user's cliphist
// settings ignored); cliphist, wl-clipboard, wtype, coreutils and grep come
// with the package.
//
// - History: $XDG_RUNTIME_DIR/myelin/clipboard.db with clipboard.history
//   "session" (RAM, gone at logout; survives a restart of the shell), else
//   $XDG_STATE_HOME/myelin/clipboard.db. Newest first, at most clipboard.max
//   entries, of them at most clipboard.maxImages images and 256 MiB of them
//   (clipboard.sh). An image over cliphist's limit (5 MB) is kept as a
//   placeholder entry (kind "large") that copies nothing.
// - Pinned: $XDG_STATE_HOME/myelin/clipboard-pinned.db, kept across reboots,
//   never trimmed. Pinning copies an entry there; unpinning one the history
//   no longer has puts it back on top of the history.
// - Password manager copies (offers with x-kde-passwordManagerHint, e.g.
//   KeePassXC) are never stored. A program that clears the clipboard (empty
//   text, Bitwarden's "Clear clipboard") removes its own copy, only that one
//   (clipboard.honorClear; the rule is in clipboard.sh).
//
// Entries come from Clip.parse (the fields and kinds are listed there). Ids
// change when the same text is copied again (cliphist stores it anew on top),
// so an entry is only good until the next refresh; copying one that is gone
// fails and refreshes. `files` says which entries name a file that exists
// (Clip.kindOf), checked after each list with a time limit.
//
// Paste: the entry is copied (wl-copy), then once the island has given the
// keyboard back (islandFocused false, at most 1 s) and the focus is back on
// the monitor a keybind opened the island from (Compositor.restoreTarget
// empty, the restore gives up by itself after 1 s), after
// clipboard.pasteDelay ms, wtype sends clipboard.pasteKeys (Shift+Insert,
// first putting the clipboard on the PRIMARY selection too; when that
// fails, the "auto" keys) to the focused window. When that monitor had no
// window focused before the island took the keyboard (Compositor.hasWindow:
// an empty workspace), it only copies.
//
// The first file that reads it (the clipboard panel) creates it, so with
// clipboard.enable off at start it never exists and touches no database.
// Turned off at run time, the watcher stops and the lists are not read
// again (moduleOn); the singleton and the lists it has stay until the shell
// restarts, and turned on again the watcher restarts.
Singleton {
    id: root

    readonly property var config: Settings.clipboard

    // Newest first
    property var entries: []
    property var pinned: []
    // The lists were read at least once
    property bool loaded: false

    // ClipboardView sets these: its panel is open, and the island's window
    // has the keyboard
    property bool viewing: false
    property bool islandFocused: false

    // Decoded image files for thumbnails: { <key>: path }, "" when decoding
    // failed. Only while the panel is open: closing it deletes the files
    // (they take RAM); opening it decodes the rows that asked again.
    property var thumbnails: ({})
    // Entries whose file path exists: { <key>: true }
    property var files: ({})

    readonly property string script: Quickshell.shellPath("modules/clipboard/clipboard.sh")
    readonly property string runtimeBase: Quickshell.env("XDG_RUNTIME_DIR") ?? ""
    readonly property string stateDir: Paths.state
    // Without XDG_RUNTIME_DIR (a Wayland session always has it): under the state folder
    readonly property string runDir: runtimeBase !== "" ? runtimeBase + "/myelin" : stateDir + "/run"
    readonly property string historyDb: (config.history === "persistent" ? stateDir : runDir) + "/clipboard.db"
    readonly property string pinnedDb: stateDir + "/clipboard-pinned.db"
    // What the last clipboard event stored (clipboard.sh's clear rule)
    readonly property string stateFile: runDir + "/clipboard-last"
    readonly property string thumbDir: runDir + "/clipboard-images"

    // Folders made, old thumbnails gone
    property bool ready: false

    // clipboard.enable (see the top)
    readonly property bool moduleOn: Settings.moduleOn("clipboard")
    readonly property bool watching: ready && moduleOn && config.watch
    readonly property int historyMax: config.max
    readonly property var watchCommand: ["wl-paste", "--watch", "sh", script, "watch", historyDb, stateFile, String(historyMax), String(config.maxImages), config.images ? "1" : "0", config.honorClear ? "1" : "0", runDir]

    // wtype's arguments for each of clipboard.pasteKeys' keys
    readonly property var keyArgs: ({
            "shift-insert": ["-M", "shift", "-k", "Insert", "-m", "shift"],
            "ctrl-v": ["-M", "ctrl", "v", "-m", "ctrl"],
            "ctrl-shift-v": ["-M", "ctrl", "-M", "shift", "v", "-m", "shift", "-m", "ctrl"]
        })

    // Entries of both lists matching `query`, pinned first (Clip.search)
    function search(query: string): var {
        return Clip.search(entries, pinned, query);
    }

    // The letters of an entry's text a search lights (Clip.ranges)
    function ranges(entry: var, query: string): var {
        return Clip.ranges(entry, query);
    }

    // The kind a row shows: a named file that exists is "file" (Clip.kindOf)
    function kindOf(entry: var): string {
        return Clip.kindOf(entry, files);
    }

    function dbPath(db: string): string {
        return db === "pinned" ? pinnedDb : historyDb;
    }

    // The type wl-copy offers an entry as
    function mimeOf(entry: var): string {
        return entry.kind === "image" ? "image/" + entry.fmt : "text/plain;charset=utf-8";
    }

    // Puts the entry on the clipboard; with `paste`, then pastes it into the
    // window that gets the keyboard once the island closed
    function pick(entry: var, paste: bool): void {
        focusWait.stop();
        pasteTimer.stop();
        pasteEntry = null;
        // A placeholder's bytes are not the image
        if (entry.kind === "large") {
            console.warn("clipboard: entry", entry.key, "is an image that was too large to keep; nothing copied");
            return;
        }
        run(["copy", dbPath(entry.db), entry.id, mimeOf(entry), runDir], code => {
            if (code !== 0) {
                console.warn("clipboard: entry", entry.key, "could not be copied; nothing pasted");
                refresh();
                return;
            }
            if (paste) {
                pasteEntry = entry;
                focusWaited = 0;
                focusWait.start();
            }
        });
    }

    // Copies the entry to the pinned list; `done(key)`, if given, gets the
    // pinned copy's key before the lists are read again
    function pin(entry: var, done: var): void {
        if (entry.db === "pinned")
            return;
        run(["pin", historyDb, pinnedDb, entry.id, runDir], (code, out) => {
            const id = out.trim();
            if (code === 0 && /^[0-9]+$/.test(id) && done)
                done(Clip.keyOf("pinned", id));
            refresh();
        });
    }

    // Off the pinned list; back on top of the history when it has gone from
    // there meanwhile
    function unpin(entry: var): void {
        if (entry.db === "pinned")
            run(["unpin", historyDb, pinnedDb, entry.id, runDir, String(historyMax), String(config.maxImages)], () => refresh());
    }

    // Deletes the entry from its list (history or pinned)
    function remove(entry: var): void {
        run(["delete", dbPath(entry.db), entry.id], () => refresh());
    }

    // Empties the history; pinned entries stay
    function clearHistory(): void {
        run(["wipe", historyDb], () => refresh());
    }

    // Reads both lists again
    function refresh(): void {
        if (!ready)
            return;
        historyList.load(historyDb);
        pinnedList.load(pinnedDb);
    }

    // A list run ended; false when it failed. Only cliphist's "please store
    // something first" (no database yet) means empty; any other failure
    // keeps the entries shown (the list tries once more, see Lister).
    function listed(db: string, code: int, out: string, err: string): bool {
        if (code !== 0 && !err.includes("please store something first")) {
            console.warn(`clipboard: listing the ${db} entries failed: ${err.trim()}`);
            return false;
        }
        const list = code === 0 ? Clip.parse(out, db, db === "pinned" ? pinned : entries) : [];
        if (db === "pinned")
            pinned = list;
        else
            entries = list;
        loaded = true;
        dropThumbnails();
        checkFiles();
        return true;
    }

    // Which entries' file paths exist (`~` is the home folder): `exists` in
    // a process of its own, so a path on a hung network mount delays
    // nothing else; after existsTimeout the paths found so far count
    function checkFiles(): void {
        if (existsJob.running) {
            existsJob.again = true;
            return;
        }
        const home = Quickshell.env("HOME") ?? "";
        const keys = {};
        for (const e of entries.concat(pinned)) {
            if (e.path === "")
                continue;
            const p = e.path.startsWith("~/") ? home + e.path.substring(1) : e.path;
            keys[p] = (keys[p] ?? []).concat([e.key]);
        }
        const paths = Object.keys(keys);
        if (paths.length === 0) {
            files = {};
            return;
        }
        existsJob.keys = keys;
        existsJob.command = ["timeout", String(existsTimeout), "sh", script, "exists"].concat(paths);
        existsJob.running = true;
    }
    // Seconds
    readonly property int existsTimeout: 2

    // Thumbnails of entries no list has any more: files removed
    function dropThumbnails(): void {
        const live = new Set(entries.concat(pinned).map(e => e.key));
        wanted = wanted.filter(e => live.has(e.key));
        const keep = {};
        const gone = [];
        for (const key of Object.keys(thumbnails)) {
            if (live.has(key))
                keep[key] = thumbnails[key];
            else if (thumbnails[key] !== "")
                gone.push(thumbnails[key]);
        }
        if (Object.keys(keep).length === Object.keys(thumbnails).length)
            return;
        thumbnails = keep;
        if (gone.length > 0)
            run(["remove"].concat(gone), null);
    }

    // An image row asks for its picture; decoded once while the panel is
    // open, one at a time
    function requestThumbnail(entry: var): void {
        if (entry.kind !== "image")
            return;
        if (!wanted.some(e => e.key === entry.key))
            wanted = wanted.concat([entry]);
        if (!viewing || entry.key in thumbnails || thumbQueue.some(e => e.key === entry.key) || thumbJob.entry?.key === entry.key)
            return;
        thumbQueue = thumbQueue.concat([entry]);
        nextThumbnail();
    }
    property var thumbQueue: []
    // The image entries whose rows asked for a picture
    property var wanted: []

    // The panel closed: every thumbnail file goes (a decode still running
    // removes its own when it ends). Decodes wait until the folder is empty.
    function emptyThumbnails(): void {
        thumbQueue = [];
        thumbnails = {};
        emptying = true;
        run(["empty", thumbDir], () => {
            emptying = false;
            nextThumbnail();
        });
    }
    property bool emptying: false

    function nextThumbnail(): void {
        if (thumbJob.running || thumbQueue.length === 0 || !ready || !viewing || emptying)
            return;
        const e = thumbQueue[0];
        thumbQueue = thumbQueue.slice(1);
        thumbJob.entry = e;
        thumbJob.file = `${thumbDir}/${e.key}.${e.fmt}`;
        thumbJob.code = -1;
        thumbJob.command = ["sh", script, "thumb", dbPath(e.db), e.id, thumbJob.file];
        thumbJob.running = true;
    }

    // Helper runs, one at a time: `args` for clipboard.sh, `done(code,
    // stdout, stderr)` after. A failure is logged unless `quiet` (then
    // `done` handles it).
    function run(args: var, done: var, quiet: bool): void {
        jobs = jobs.concat([
            {
                args: args,
                done: done,
                quiet: quiet ?? false
            }
        ]);
        nextJob();
    }
    property var jobs: []

    function nextJob(): void {
        if (job.running || job.current !== null || jobs.length === 0)
            return;
        job.current = jobs[0];
        jobs = jobs.slice(1);
        job.code = -1;
        job.command = ["sh", script].concat(job.current.args);
        job.running = true;
    }

    // The keys for a paste (a keyArgs name): the setting, "auto" by autoKeys
    function pasteKeys(entry: var): string {
        return config.pasteKeys !== "auto" ? config.pasteKeys : autoKeys(entry);
    }

    // "auto": by the focused window, Ctrl+Shift+V in a terminal, else (and
    // for an image) Ctrl+V
    function autoKeys(entry: var): string {
        if (entry.kind === "image")
            return "ctrl-v";
        const top = ToplevelManager.activeToplevel;
        const app = top ? top.appId.toLowerCase() : "";
        return config.terminals.some(t => t.toLowerCase() === app) && app !== "" ? "ctrl-shift-v" : "ctrl-v";
    }

    // The focus is back where the paste goes: keys for the window that had
    // it before the island. None there (an empty workspace): copied only.
    // Shift+Insert first puts the clipboard (the entry) on PRIMARY as well;
    // when that fails the keys are autoKeys' instead (a terminal would paste
    // an older PRIMARY), with one warning per run.
    function sendPaste(): void {
        const entry = pasteEntry;
        pasteEntry = null;
        if (!entry)
            return;
        if (!Compositor.hasWindow(Compositor.focusedOutput)) {
            console.info("clipboard: no window, copied only");
            return;
        }
        const keys = pasteKeys(entry);
        if (keys === "shift-insert")
            run(["primary", mimeOf(entry), runDir], (code, out, err) => {
                if (code === 0) {
                    typeKeys(keys);
                    return;
                }
                const instead = autoKeys(entry);
                if (!primaryWarned) {
                    primaryWarned = true;
                    console.warn(`clipboard: the PRIMARY selection could not be set (exit ${code}${err.trim() ? ": " + err.trim() : ""}); pasting with the "auto" keys (Ctrl+V, Ctrl+Shift+V in a terminal) instead of Shift+Insert`);
                }
                typeKeys(instead);
            }, true);
        else
            typeKeys(keys);
    }
    property bool primaryWarned: false

    function typeKeys(keys: string): void {
        wtype.command = ["wtype"].concat(keyArgs[keys]);
        wtype.running = true;
    }

    // The entry a paste waits to send keys for
    property var pasteEntry: null
    property int focusWaited: 0

    // The watcher: (re)started to match the settings
    function syncWatcher(): void {
        watchRetry.stop();
        if (!watching) {
            if (watcher.running) {
                watcher.expectedStop = true;
                watcher.running = false;
            }
            return;
        }
        if (watcher.running) {
            if (JSON.stringify(watcher.command) === JSON.stringify(watchCommand))
                return;
            watcher.expectedStop = true;
            watcher.running = false;
        }
        watcher.didStart = false;
        watcher.command = watchCommand;
        watcher.running = true;
    }

    // wl-paste ended on its own: a new try after 1 s, then less often (up to
    // a minute) while it keeps failing; one warning per run of failures. Not
    // found at all: one warning, no retries until the settings change.
    function watcherStopped(): void {
        if (watcher.expectedStop) {
            watcher.expectedStop = false;
            return;
        }
        if (!watching)
            return;
        if (!watcher.didStart) {
            console.warn("clipboard: wl-paste not found, no clipboard history");
            return;
        }
        if (Date.now() - watcher.startedAt > 10000)
            watcher.failures = 0;
        watcher.failures++;
        if (watcher.failures === 1)
            console.warn(`clipboard: wl-paste stopped${watcher.lastError ? ": " + watcher.lastError : ""}; restarting`);
        watchRetry.interval = Math.min(60000, 1000 * Math.pow(2, watcher.failures - 1));
        watchRetry.restart();
    }

    onWatchCommandChanged: Qt.callLater(syncWatcher)
    onWatchingChanged: Qt.callLater(syncWatcher)
    // Another db's ids can equal the old one's: forget the old entries and
    // their thumbnails (keyed history-<id>) before listing the new db
    onHistoryDbChanged: {
        entries = [];
        dropThumbnails();
        refresh();
    }
    onViewingChanged: {
        if (viewing) {
            refresh();
            for (const e of wanted)
                requestThumbnail(e);
        } else {
            emptyThumbnails();
        }
    }

    Component.onCompleted: {
        if (runtimeBase === "")
            console.warn("clipboard: XDG_RUNTIME_DIR is not set; the session history goes to", runDir);
        run(["init", runDir, stateDir, thumbDir], code => {
            if (code !== 0)
                console.warn("clipboard: could not create", runDir, "or", stateDir);
        });
        run(["empty", thumbDir], () => {
            ready = true;
            refresh();
            nextThumbnail();
        });
    }

    Process {
        id: watcher

        property bool didStart: false
        property real startedAt: 0
        property int failures: 0
        property bool expectedStop: false
        property string lastError: ""

        onStarted: {
            didStart = true;
            startedAt = Date.now();
            lastError = "";
        }
        onRunningChanged: if (!running)
            root.watcherStopped()

        // One line per clipboard event (what happened, never the content)
        stdout: SplitParser {
            onRead: line => {
                console.info("clipboard:", line);
                if (/^(stored|cleared) /.test(line) && root.viewing)
                    changed.restart();
            }
        }
        stderr: SplitParser {
            onRead: line => {
                watcher.lastError = line;
                console.warn("clipboard:", line);
            }
        }
    }

    Timer {
        id: watchRetry

        onTriggered: if (root.watching && !watcher.running) {
            watcher.didStart = false;
            watcher.command = root.watchCommand;
            watcher.running = true;
        }
    }

    // Copies in a burst refresh the open panel once
    Timer {
        id: changed

        interval: 150
        onTriggered: root.refresh()
    }

    component Lister: Process {
        id: lister

        required property string db
        // Asked again while running: runs once more afterwards
        property bool again: false
        property string path: ""
        property int code: -1
        // A failed list runs once more after 300 ms; a success allows the
        // next retry
        property int retries: 1
        property Timer retry: Timer {
            interval: 300
            onTriggered: lister.load(root.dbPath(lister.db))
        }

        function load(p: string): void {
            // The module turned off: the history files stay unread
            if (!root.moduleOn)
                return;
            if (running) {
                again = true;
                return;
            }
            path = p;
            code = -1;
            command = ["sh", root.script, "list", p];
            running = true;
        }

        onExited: c => code = c
        onRunningChanged: {
            if (running)
                return;
            // A list of a database the settings moved away from meanwhile
            // counts for nothing
            if (path === root.dbPath(db)) {
                if (root.listed(db, code, out.text, err.text)) {
                    retries = 1;
                } else if (retries > 0 && !again) {
                    retries--;
                    retry.restart();
                }
            }
            if (again) {
                again = false;
                Qt.callLater(() => lister.load(root.dbPath(lister.db)));
            }
        }

        stdout: StdioCollector {
            id: out
        }
        stderr: StdioCollector {
            id: err
        }
    }

    Lister {
        id: historyList

        db: "history"
    }

    Lister {
        id: pinnedList

        db: "pinned"
    }

    Process {
        id: job

        property var current: null
        property int code: -1

        onExited: c => code = c
        onRunningChanged: {
            if (running || current === null)
                return;
            const done = current;
            current = null;
            if (code !== 0 && !done.quiet)
                console.warn(`clipboard: ${done.args[0]} failed${jobErr.text.trim() ? ": " + jobErr.text.trim() : ""}`);
            if (done.done)
                done.done(code, jobOut.text, jobErr.text);
            Qt.callLater(root.nextJob);
        }

        stdout: StdioCollector {
            id: jobOut
        }
        stderr: StdioCollector {
            id: jobErr
        }
    }

    Process {
        id: thumbJob

        property var entry: null
        property string file: ""
        property int code: -1

        onExited: c => code = c
        onRunningChanged: {
            if (running || entry === null)
                return;
            if (root.viewing) {
                const t = Object.assign({}, root.thumbnails);
                t[entry.key] = code === 0 ? file : "";
                root.thumbnails = t;
            } else if (code === 0) {
                root.run(["remove", file], null);
            }
            entry = null;
            Qt.callLater(root.nextThumbnail);
        }
    }

    Process {
        id: existsJob

        // { <path>: [<key>] } of this run
        property var keys: ({})
        // Asked again while running: runs once more afterwards
        property bool again: false
        property int code: -1

        onStarted: code = -1
        onExited: c => code = c
        onRunningChanged: {
            if (running)
                return;
            const found = {};
            for (const p of existsOut.text.split("\n")) {
                for (const k of keys[p] ?? [])
                    found[k] = true;
            }
            root.files = found;
            if (code === 124)
                console.warn(`clipboard: checking which copied paths exist took over ${root.existsTimeout} s; the rest show as text`);
            else if (code !== 0)
                console.warn("clipboard: checking which copied paths exist failed (exit " + code + ")");
            if (again) {
                again = false;
                Qt.callLater(root.checkFiles);
            }
        }

        stdout: StdioCollector {
            id: existsOut
        }
    }

    // Waits for the island to give the keyboard back to a window, and for
    // the focus to be back on the window that had it before the island (else
    // the paste and its terminal check would go to the window under the
    // island). Only the island's part counts towards the 1 s.
    Timer {
        id: focusWait

        interval: 20
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!root.islandFocused) {
                if (Compositor.restoreTarget !== "")
                    return;
                stop();
                pasteTimer.interval = root.config.pasteDelay;
                pasteTimer.start();
                return;
            }
            root.focusWaited += interval;
            if (root.focusWaited >= 1000) {
                stop();
                root.pasteEntry = null;
                console.warn("clipboard: the island kept the keyboard; copied, not pasted");
            }
        }
    }

    Timer {
        id: pasteTimer

        onTriggered: root.sendPaste()
    }

    Process {
        id: wtype

        property bool warned: false

        onExited: code => {
            if (code !== 0 && !warned) {
                warned = true;
                console.warn("clipboard: wtype failed (exit " + code + "); copied, not pasted");
            }
        }
        stderr: SplitParser {
            onRead: line => console.warn("clipboard: wtype:", line)
        }
    }
}
