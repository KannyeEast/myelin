pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// Files of the notification server (Notifications): the history, the small
// state file (Do not disturb, muted apps) and the image cache.
//
// - $XDG_STATE_HOME/myelin/notifications.json (else ~/.local/state/myelin/):
//   the history, with message texts. Only while notifications.history.persist
//   is on; switching it off deletes the file and the image cache.
// - $XDG_STATE_HOME/myelin/notifications-state.json: Do not disturb and the
//   muted apps, kept whatever history.persist says.
// - $XDG_CACHE_HOME/myelin/notification-images/ (else ~/.cache/myelin/): a
//   small copy of each entry's image, so the history still shows it after a
//   restart (image-data dies with the notification, screenshot tools overwrite
//   their file).
//
// The folders are made 0700 and the files 600 before the first write (FileView
// would create them with the umask's modes); a later write keeps the mode.
// Nothing here logs a notification's text.
Scope {
    id: root

    property bool persist: true

    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/myelin"
    readonly property string imageDir: (Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache") + "/myelin/notification-images"
    readonly property string historyPath: stateDir + "/notifications.json"
    readonly property string statePath: stateDir + "/notifications-state.json"

    // The folders and files exist with their modes and both files were read;
    // before that nothing is written, so an early save can't wipe the history
    readonly property bool ready: prepared && stateRead && historyRead
    property bool prepared: false
    property bool stateRead: false
    property bool historyRead: false

    // The files' contents once read: [entry fields] and { dnd, dndUntil, muted }
    signal historyLoaded(var entries)
    signal stateLoaded(var state)

    // Called by Notifications. A write goes out on the next turn of the event
    // loop, so the changes of one turn share it. No longer wait: a reload or
    // the shell's exit interrupts the engine before any cleanup code could
    // still write, so a waiting change would be lost (a dismissed one coming
    // back). The files are small; a progress update a second costs nothing.
    property var historyData: null
    property var stateData: null

    function saveHistory(entries: var): void {
        if (!persist)
            return;
        historyData = entries;
        historyTimer.restart();
    }

    function saveState(state: var): void {
        stateData = state;
        stateTimer.restart();
    }

    // Writes what waits now, blocking. Best effort only: on a reload or exit
    // the engine is usually interrupted before this runs.
    function flush(): void {
        historyFile.blockWrites = true;
        stateFile.blockWrites = true;
        if (historyTimer.running) {
            historyTimer.stop();
            writeHistory();
        }
        if (stateTimer.running) {
            stateTimer.stop();
            writeState();
        }
    }

    function writeHistory(): void {
        if (ready && persist && historyData !== null)
            historyFile.setText(JSON.stringify({
                version: 1,
                entries: historyData
            }));
    }

    function writeState(): void {
        if (ready && stateData !== null)
            stateFile.setText(JSON.stringify(stateData));
    }

    // Image files to delete, gathered and removed in one go
    property list<string> doomed: []

    function deleteImage(path: string): void {
        // Only files in the image folder, also when the history file was edited
        if (path === "" || !path.startsWith(imageDir + "/") || path.includes("/../"))
            return;
        doomed = [...doomed, path];
        Qt.callLater(deleteDoomed);
    }

    function deleteDoomed(): void {
        if (doomed.length === 0 || remover.running)
            return;
        remover.command = ["rm", "-f", "--", ...doomed];
        doomed = [];
        remover.running = true;
    }

    // Keeps only the image files the history refers to (a crash or a reload
    // can leave others behind)
    function sweepImages(keep: var): void {
        sweepKeep = keep;
        sweeper.running = true;
    }
    property var sweepKeep: []

    // Saves a small copy of `source` (an image URL) for an entry; `done` gets
    // the file's path, or "" if it failed
    function saveImage(source: string, name: string, done: var): void {
        if (!persist || source === "")
            return;
        jobs = [...jobs, {
                source: source,
                path: `${imageDir}/${name}.png`,
                done: done
            }];
        Qt.callLater(nextJob);
    }

    property var jobs: []
    // The job the grabber works on, null between jobs
    property var job: null

    function nextJob(): void {
        if (job !== null || jobs.length === 0 || !ready)
            return;
        job = jobs[0];
        jobs = jobs.slice(1);
        jobTimer.restart();
    }

    function finishJob(path: string): void {
        if (job === null)
            return;
        const done = job.done;
        job = null;
        jobTimer.stop();
        done(path);
        Qt.callLater(nextJob);
    }

    function grab(image: Image): void {
        if (job === null || image.status !== Image.Ready)
            return;
        const current = job;
        const ok = image.grabToImage(result => {
            if (job === current)
                finishJob(result.saveToFile(current.path) ? current.path : "");
        }, Qt.size(root.imageSize, root.imageSize));
        if (!ok)
            finishJob("");
    }

    readonly property int imageSize: 96

    onPersistChanged: {
        if (persist) {
            prepared = false;
            historyRead = false;
            runPrepare();
        } else {
            historyTimer.stop();
            historyData = null;
            jobs = [];
            finishJob("");
            historyFile.path = "";
            dropper.running = true;
        }
    }

    // The command is built here, not bound: a binding on `persist` may update
    // only after onPersistChanged ran, and the old list would make the history
    // file again
    function runPrepare(): void {
        const paths = [stateDir + "/", statePath].concat(persist ? [imageDir + "/", historyPath] : []);
        prepare.command = ["sh", "-c", 'umask 077; for p; do case "$p" in */) mkdir -p "$p" ;; *) [ -e "$p" ] || : > "$p" ;; esac; done', "sh", ...paths];
        prepare.running = true;
    }

    Component.onCompleted: runPrepare()
    Component.onDestruction: flush()

    // Folders (given with a trailing /) 0700 and empty files 600 where
    // missing, before FileView reads or writes them (runPrepare()); then the
    // files load
    Process {
        id: prepare

        onExited: (code, status) => {
            if (code !== 0)
                console.warn("notifications: could not create", root.stateDir, "or", root.imageDir);
            stateFile.path = root.statePath;
            if (root.persist)
                historyFile.path = root.historyPath;
            else
                root.historyRead = true;
            root.prepared = true;
        }
    }

    // Persist switched off: the history file and the image cache go
    Process {
        id: dropper

        command: ["rm", "-rf", "--", root.historyPath, root.imageDir]
    }

    Process {
        id: remover

        onExited: Qt.callLater(root.deleteDoomed)
    }

    Process {
        id: sweeper

        command: ["find", root.imageDir, "-maxdepth", "1", "-type", "f"]
        stdout: StdioCollector {
            onStreamFinished: {
                for (const path of text.split("\n")) {
                    if (path !== "" && !root.sweepKeep.includes(path))
                        root.deleteImage(path);
                }
            }
        }
    }

    // Writes what was saved before the files were read
    onReadyChanged: {
        if (!ready)
            return;
        writeHistory();
        writeState();
        Qt.callLater(nextJob);
    }

    function parse(text: string): var {
        if (text.trim() === "")
            return null;
        try {
            return JSON.parse(text);
        } catch (e) {
            return undefined;
        }
    }

    FileView {
        id: historyFile

        // Only this shell writes it; no need to follow changes
        watchChanges: false
        printErrors: false
        onLoaded: {
            const data = root.parse(text());
            if (data === undefined)
                console.warn("notifications: the history file is not valid JSON; starting empty");
            root.historyLoaded(data && Array.isArray(data.entries) ? data.entries : []);
            root.historyRead = true;
        }
        onLoadFailed: {
            root.historyLoaded([]);
            root.historyRead = true;
        }
    }

    FileView {
        id: stateFile

        watchChanges: false
        printErrors: false
        onLoaded: {
            const data = root.parse(text());
            if (data === undefined)
                console.warn("notifications: the state file is not valid JSON; using the defaults");
            root.stateLoaded(data && typeof data === "object" ? data : {});
            root.stateRead = true;
        }
        onLoadFailed: {
            root.stateLoaded({});
            root.stateRead = true;
        }
    }

    Timer {
        id: historyTimer

        interval: 0
        onTriggered: root.writeHistory()
    }

    Timer {
        id: stateTimer

        interval: 0
        onTriggered: root.writeState()
    }

    // A grab that never finishes (image never loads, surface never drawn)
    Timer {
        id: jobTimer

        interval: 5000
        onTriggered: root.finishJob("")
    }

    // grabToImage only renders an item that sits in a window being drawn; a
    // service has none. This tiny transparent layer surface takes no input
    // and is mapped only while images wait to be saved (a fresh one each
    // time, so a monitor going away can't leave a dead one). The image in it
    // is drawn invisibly at the saved size.
    LazyLoader {
        active: root.job !== null || root.jobs.length > 0

        // qmllint disable uncreatable-type
        PanelWindow {
            // qmllint enable uncreatable-type
            implicitWidth: 1
            implicitHeight: 1
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            // Above fullscreen windows, so the compositor keeps drawing it
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "myelin-grab"
            mask: Region {}

            Image {
                id: picture

                width: root.imageSize
                height: root.imageSize
                opacity: 0
                asynchronous: true
                cache: false
                fillMode: Image.PreserveAspectCrop
                sourceSize: Qt.size(root.imageSize, root.imageSize)
                source: root.job !== null ? root.job.source : ""
                onStatusChanged: {
                    if (status === Image.Ready)
                        root.grab(picture);
                    else if (status === Image.Error)
                        root.finishJob("");
                }
            }
        }
    }
}
