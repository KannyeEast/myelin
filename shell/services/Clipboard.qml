pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// Clipboard history: cliphist databases, filled by a watcher the shell runs
// itself (`wl-paste --watch`, one services/clipboard.sh run per copy). All
// cliphist calls go through that script (umask 077, the user's cliphist
// settings ignored); cliphist, wl-clipboard, wtype, coreutils and grep come
// with the package.
//
// - History: $XDG_RUNTIME_DIR/myelin/clipboard.db with clipboard.history
//   "session" (RAM, gone at logout; survives a restart of the shell), else
//   $XDG_STATE_HOME/myelin/clipboard.db. Newest first, at most
//   clipboard.maxItems entries, of them at most clipboard.maxImages images.
// - Pinned: $XDG_STATE_HOME/myelin/clipboard-pinned.db, kept across reboots,
//   never trimmed. Pinning copies an entry there.
// - Password manager copies (offers with x-kde-passwordManagerHint, e.g.
//   KeePassXC) are never stored. A program that clears the clipboard (empty
//   text, Bitwarden's "Clear clipboard") removes its own copy, only that one
//   (clipboard.honorClear; the rule is in clipboard.sh).
//
// Entry: { key ("<db>-<id>"), id, db ("history" | "pinned"), preview (as
// cliphist lists it), text (what the panel shows and search looks at),
// lower, image, fmt, w, h, size }. Ids change when the same text is copied
// again (cliphist stores it anew on top), so an entry is only good until the
// next refresh; copying one that is gone fails and refreshes.
//
// Paste: the entry is copied (wl-copy), then once the island has given the
// keyboard back (islandFocused false, at most 1 s) and the focus is back on
// the monitor a keybind opened the island from (Compositor.restoreTarget
// empty, the restore gives up by itself after 1 s), after
// clipboard.pasteDelay ms, wtype sends Ctrl+V (or Ctrl+Shift+V in a
// terminal) to the focused window.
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

    // Decoded image files for thumbnails: { <key>: path }, "" when decoding failed
    property var thumbnails: ({})

    readonly property string script: Quickshell.shellPath("services/clipboard.sh")
    readonly property string runtimeBase: Quickshell.env("XDG_RUNTIME_DIR") ?? ""
    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/myelin"
    // Without XDG_RUNTIME_DIR (a Wayland session always has it): under the state folder
    readonly property string runDir: runtimeBase !== "" ? runtimeBase + "/myelin" : stateDir + "/run"
    readonly property string historyDb: (config.history === "persistent" ? stateDir : runDir) + "/clipboard.db"
    readonly property string pinnedDb: stateDir + "/clipboard-pinned.db"
    // What the last clipboard event stored (clipboard.sh's clear rule)
    readonly property string stateFile: runDir + "/clipboard-last"
    readonly property string thumbDir: runDir + "/clipboard-images"

    // Folders made, old thumbnails gone
    property bool ready: false

    readonly property bool watching: ready && config.watch
    readonly property var watchCommand: ["wl-paste", "--watch", "sh", script, "watch", historyDb, stateFile, String(config.maxItems), String(config.maxImages), config.images ? "1" : "0", config.honorClear ? "1" : "0", runDir]

    readonly property list<string> ctrlV: ["-M", "ctrl", "v", "-m", "ctrl"]
    readonly property list<string> ctrlShiftV: ["-M", "ctrl", "-M", "shift", "v", "-m", "shift", "-m", "ctrl"]

    // Entries of both lists matching every word of `query` (any case),
    // pinned first. A history text entry that is also pinned (same preview,
    // not cut short) shows only once.
    function search(query: string): var {
        const words = query.toLowerCase().split(/\s+/).filter(w => w !== "");
        const match = e => words.every(w => e.lower.includes(w));
        const pinnedTexts = new Set(pinned.filter(p => !p.image && !p.preview.endsWith("…")).map(p => p.preview));
        return pinned.filter(match).concat(entries.filter(e => match(e) && !(!e.image && pinnedTexts.has(e.preview))));
    }

    function dbPath(db: string): string {
        return db === "pinned" ? pinnedDb : historyDb;
    }

    // The type wl-copy offers an entry as
    function mimeOf(entry: var): string {
        return entry.image ? "image/" + entry.fmt : "text/plain;charset=utf-8";
    }

    // Puts the entry on the clipboard; with `paste`, then pastes it into the
    // window that gets the keyboard once the island closed
    function pick(entry: var, paste: bool): void {
        focusWait.stop();
        pasteTimer.stop();
        pasteEntry = null;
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

    function pin(entry: var): void {
        if (entry.db === "pinned")
            return;
        run(["pin", historyDb, pinnedDb, entry.id, runDir], () => refresh());
    }

    function unpin(entry: var): void {
        if (entry.db === "pinned")
            remove(entry);
    }

    // Deletes the entry from its list (history or pinned)
    function remove(entry: var): void {
        run(["delete", dbPath(entry.db), entry.id], () => refresh());
    }

    // Empties the history; pinned entries stay
    function clearHistory(): void {
        run(["wipe", historyDb], () => refresh());
    }

    // Puts `text` on the clipboard (the launcher's calculator result).
    // Quickshell owns the selection and keeps offering it while it runs.
    // Called while the island still has the keyboard: a Wayland compositor
    // takes a new selection only from a client with focus.
    function copyText(text: string): void {
        Quickshell.clipboardText = text;
    }

    // Reads both lists again
    function refresh(): void {
        if (!ready)
            return;
        historyList.load(historyDb);
        pinnedList.load(pinnedDb);
    }

    // The list output as entries; entries unchanged since `old` are kept as
    // they were, so the panel keeps their rows
    function parse(text: string, db: string, old: var): var {
        const known = {};
        for (const e of old)
            known[e.key] = e;
        const out = [];
        for (const line of text.split("\n")) {
            const tab = line.indexOf("\t");
            const id = line.substring(0, tab);
            if (tab <= 0 || !/^[0-9]+$/.test(id))
                continue;
            const preview = line.substring(tab + 1);
            const key = db + "-" + id;
            if (known[key] && known[key].preview === preview) {
                out.push(known[key]);
                continue;
            }
            // cliphist's preview of an image: [[ binary data 12 KiB png 800x600 ]]
            const m = /^\[\[ binary data ([0-9]+ (?:B|KiB|MiB)) ([a-z]+) ([0-9]+)x([0-9]+) \]\]$/.exec(preview);
            const text = m ? `${m[2]} ${m[3]}×${m[4]} · ${m[1]}` : preview;
            out.push({
                key: key,
                id: id,
                db: db,
                preview: preview,
                text: text,
                lower: text.toLowerCase(),
                image: m !== null,
                fmt: m ? m[2] : "",
                w: m ? Number(m[3]) : 0,
                h: m ? Number(m[4]) : 0,
                size: m ? m[1] : ""
            });
        }
        return out;
    }

    // A list run ended; false when it failed. Only cliphist's "please store
    // something first" (no database yet) means empty; any other failure
    // keeps the entries shown (the list tries once more, see Lister).
    function listed(db: string, code: int, out: string, err: string): bool {
        if (code !== 0 && !err.includes("please store something first")) {
            console.warn(`clipboard: listing the ${db} entries failed: ${err.trim()}`);
            return false;
        }
        const list = code === 0 ? parse(out, db, db === "pinned" ? pinned : entries) : [];
        if (db === "pinned")
            pinned = list;
        else
            entries = list;
        loaded = true;
        dropThumbnails();
        return true;
    }

    // Thumbnails of entries no list has any more: files removed
    function dropThumbnails(): void {
        const live = new Set(entries.concat(pinned).map(e => e.key));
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

    // An image row on screen asks for its picture; decoded once, one at a time
    function requestThumbnail(entry: var): void {
        if (!entry.image || entry.key in thumbnails || thumbQueue.some(e => e.key === entry.key) || thumbJob.entry?.key === entry.key)
            return;
        thumbQueue = thumbQueue.concat([entry]);
        nextThumbnail();
    }
    property var thumbQueue: []

    function nextThumbnail(): void {
        if (thumbJob.running || thumbQueue.length === 0 || !ready)
            return;
        const e = thumbQueue[0];
        thumbQueue = thumbQueue.slice(1);
        thumbJob.entry = e;
        thumbJob.file = `${thumbDir}/${e.key}.${e.fmt}`;
        thumbJob.code = -1;
        thumbJob.command = ["sh", script, "thumb", dbPath(e.db), e.id, thumbJob.file];
        thumbJob.running = true;
    }

    // Helper runs, one at a time: `args` for clipboard.sh, `done(code)` after
    function run(args: var, done: var): void {
        jobs = jobs.concat([
            {
                args: args,
                done: done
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

    // The keys for a paste: the setting, else by the focused window
    function pasteKeys(entry: var): var {
        if (config.pasteKeys === "ctrl-v" || config.pasteKeys === "auto" && entry.image)
            return ctrlV;
        if (config.pasteKeys === "ctrl-shift-v")
            return ctrlShiftV;
        const top = ToplevelManager.activeToplevel;
        const app = top ? top.appId.toLowerCase() : "";
        return config.terminals.some(t => t.toLowerCase() === app) && app !== "" ? ctrlShiftV : ctrlV;
    }

    function sendPaste(): void {
        const entry = pasteEntry;
        pasteEntry = null;
        if (!entry)
            return;
        wtype.command = ["wtype"].concat(Array.from(pasteKeys(entry)));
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
    onViewingChanged: if (viewing)
        refresh()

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
            if (code !== 0)
                console.warn(`clipboard: ${done.args[0]} failed${jobErr.text.trim() ? ": " + jobErr.text.trim() : ""}`);
            if (done.done)
                done.done(code);
            Qt.callLater(root.nextJob);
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
            const t = Object.assign({}, root.thumbnails);
            t[entry.key] = code === 0 ? file : "";
            root.thumbnails = t;
            entry = null;
            Qt.callLater(root.nextThumbnail);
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
