pragma Singleton

import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io

import qs.lib
import qs.services

// Wallpapers: the images in wallpaper.folder and which one each monitor shows.
// The shell draws them itself (WallpaperWindow.qml); this service
// only decides the path.
//
// - The folder is listed by a FolderListModel (not recursive), which watches
//   it, so new and removed files show up. Only the formats below are listed,
//   any case. A folder that is missing at start (or when wallpaper.folder
//   changes) lists nothing; created later, it shows up only after a restart
//   or a change of wallpaper.folder.
// - What was picked is kept in $XDG_STATE_HOME/myelin/wallpaper.json (else
//   ~/.local/state/myelin/): { path, outputs: { <output>: path } }. The folder
//   is made 0700 and the file 600 before the first read, like the other
//   state files; nothing is written before it was read, and a file that is
//   not valid JSON (or not this format) is never overwritten: picks then
//   last until the shell exits, and a warning says so. The settings file is
//   never written.
// - A pick (picker, IPC, rotation) is decoded small first; only one that
//   loads is saved. One that doesn't gets a warning and changes nothing.
// - pathFor(output): with wallpaper.perScreen the output's own pick, else
//   the shared one. A file that is gone (or can't be decoded) is the
//   renderer's business: it keeps what it shows, or falls back to
//   wallpaper.default, then to the colour.
// - Rotation (wallpaper.rotate): "timed" picks a random other image every
//   wallpaper.interval minutes, "login" once per session (a marker in
//   $XDG_RUNTIME_DIR/myelin holding the boot id, so neither a restart of the
//   shell nor, with lingering, a new login in the same boot picks again).
//   With perScreen every connected monitor gets its own random image, and the
//   shared one changes too. Fewer than two images: nothing happens.
//
// Rotation, the login pick and the actions below wait until the file was read
// and the folder listed (ready); earlier calls run then.
//
// The singleton is created while the module is on (its Main.qml and the
// picker's view, which exist only then, read it) and lives until the shell
// ends: after the module turned off it rotates nothing and makes no login
// pick (both ask `moduleOn`), and a pick needs the picker or IPC, both gone.
Singleton {
    id: root

    readonly property var config: Settings.wallpaper
    // The module is on (wallpaper.enable)
    readonly property bool moduleOn: Settings.moduleOn("wallpaper")

    // What the package's Qt image plugins read (qtbase, qtsvg, qtimageformats,
    // kimageformats; each was test-loaded). Only these are listed and accepted.
    readonly property list<string> formats: ["jpg", "jpeg", "png", "webp", "bmp", "gif", "tif", "tiff", "avif", "jxl", "heic", "heif", "svg"]

    readonly property string dir: expand(config.folder)

    // The folder's images, sorted by name: [{ path, name }]
    property var items: []

    // The connected monitors, for the picker: [{ name (the output), label,
    // aspect (width over height) }]. The label is the monitor's model, with
    // the output name after it when another one has the same model; the
    // output name without a model.
    readonly property var screens: {
        const all = [];
        for (const s of Quickshell.screens)
            all.push(s);
        return all.map(s => ({
                    name: s.name,
                    label: s.model === "" ? s.name : all.filter(o => o.model === s.model).length > 1 ? `${s.model} · ${s.name}` : s.model,
                    aspect: s.height > 0 ? s.width / s.height : 16 / 9
                }));
    }

    // What was picked: the shared image and each output's own
    property string path: ""
    property var outputs: ({})

    // The picker's preview (wallpaper.preview): shown instead of the pick on
    // previewOutput ("" = every output) while set
    property string previewPath: ""
    property string previewOutput: ""
    // The preview ended while its pick was still being checked: it goes once
    // that is done, so the desktop doesn't flash back to the old image
    property bool previewHeld: false

    readonly property string stateDir: Paths.state
    readonly property string statePath: stateDir + "/wallpaper.json"
    readonly property string runtimeBase: Quickshell.env("XDG_RUNTIME_DIR") ?? ""
    // Without XDG_RUNTIME_DIR (a Wayland session always has it): under the state folder
    readonly property string runDir: runtimeBase !== "" ? runtimeBase + "/myelin" : stateDir + "/run"
    readonly property string loginMarker: runDir + "/wallpaper-login"

    property bool stateRead: false
    // The file could not be read as picks: never written
    property bool broken: false
    // Whether wallpaper.folder is a folder, checked at start and whenever it
    // changes (`checkedDir`: the value the answer is for). FolderListModel
    // can't tell: given a missing folder at start it lists the shell's own
    // folder instead, later it stays empty and never gets ready.
    property bool dirExists: false
    property string checkedDir: ""
    property string checkingDir: ""
    readonly property bool dirChecked: checkedDir === dir
    // The folder was read: the model holds our folder and isn't loading
    // (Ready, or Null for one it can't read)
    readonly property bool listed: dirChecked && (!dirExists || folder.status !== FolderListModel.Loading && samePath(String(folder.folder), dir))
    // `items` is the listing of the folder now (relist ran after `listed`)
    property bool itemsCurrent: false
    readonly property bool ready: stateRead && itemsCurrent

    // Calls waiting for ready
    property var pending: []

    // Picks being decoded one after another: [{ file, done }]
    property var probes: []

    // "~" and "~/…" are the home folder
    function expand(p: string): string {
        const home = Quickshell.env("HOME") ?? "";
        return p === "~" ? home : p.startsWith("~/") ? home + p.substring(1) : p;
    }

    // A file URL for an image or folder path (names may hold "#", "?", "%")
    function url(p: string): string {
        return p === "" ? "" : "file://" + p.split("/").map(encodeURIComponent).join("/");
    }

    function samePath(u: string, p: string): bool {
        const strip = s => s.length > 1 && s.endsWith("/") ? s.substring(0, s.length - 1) : s;
        return strip(decodeURIComponent(u.replace(/^file:\/\//, ""))) === strip(p);
    }

    // What is wrong with a path to pick, or ""
    function problem(file: string): string {
        if (!file.startsWith("/"))
            return `not an absolute path: ${file}`;
        const dot = file.lastIndexOf(".");
        const ext = dot > file.lastIndexOf("/") ? file.substring(dot + 1).toLowerCase() : "";
        if (!formats.includes(ext))
            return `not an image this shell reads (${formats.join(", ")}): ${file}`;
        return "";
    }

    // A warning logged once per key (Log, tag "wallpaper")
    function warnOnce(key: string, text: string): void {
        Log.warnOnce("wallpaper", key, text);
    }

    // The image `output` shows (without a preview): its own pick with
    // perScreen, else the shared one
    function pathFor(output: string): string {
        if (config.perScreen && output !== "" && (outputs[output] ?? "") !== "")
            return outputs[output];
        return path;
    }

    // What `output` should show now, the preview included
    function shownFor(output: string): string {
        if (previewPath !== "" && (previewOutput === "" || previewOutput === output))
            return previewPath;
        return pathFor(output);
    }

    // Picks `p` for `output` (with perScreen; else for every output). Returns
    // "ok" or what is wrong with the path; whether the file loads is checked
    // afterwards (a warning when it doesn't).
    function set(p: string, output: string): string {
        return put(p, output, false);
    }

    // Picks `p` for every output, their own picks dropped (the picker's
    // "All screens"); answers like set()
    function setAll(p: string): string {
        return put(p, "", true);
    }

    function put(p: string, output: string, clear: bool): string {
        const file = expand(p);
        const wrong = problem(file);
        if (wrong !== "") {
            console.warn("wallpaper:", wrong);
            return wrong;
        }
        probe(file, () => whenReady(() => commit(file, output, clear)));
        return "ok";
    }

    // The next (`delta` 1) or previous (-1) image of the folder after what
    // `output` shows; from outside the folder: the first or the last
    function step(delta: int, output: string): void {
        whenReady(() => {
            const n = items.length;
            if (n === 0)
                return;
            const i = items.findIndex(it => it.path === pathFor(output));
            const j = i < 0 ? (delta > 0 ? 0 : n - 1) : ((i + delta) % n + n) % n;
            set(items[j].path, output);
        });
    }

    function random(output: string): void {
        whenReady(() => {
            const p = randomOther(pathFor(output));
            if (p !== "")
                set(p, output);
        });
    }

    // A random image of the folder other than `current`; "" with fewer than two
    function randomOther(current: string): string {
        const others = items.filter(it => it.path !== current);
        if (items.length < 2 || others.length === 0)
            return "";
        return others[Math.floor(Math.random() * others.length)].path;
    }

    // Rotation: a new shared image, and with perScreen one per connected output
    function rotate(): void {
        const shared = randomOther(path);
        if (shared === "")
            return;
        set(shared, "");
        if (!config.perScreen)
            return;
        for (const s of Quickshell.screens) {
            const p = s.name !== "" ? randomOther(pathFor(s.name)) : "";
            if (p !== "")
                set(p, s.name);
        }
    }

    // The picker's preview of `p` on `output`
    function preview(p: string, output: string): void {
        previewHeld = false;
        previewPath = p;
        previewOutput = config.perScreen ? output : "";
    }

    // Ends the preview: the picked image again. A preview being picked right
    // now stays until that pick is checked.
    function stopPreview(): void {
        if (previewPath !== "" && probes.some(pr => pr.file === previewPath)) {
            previewHeld = true;
            return;
        }
        previewHeld = false;
        previewPath = "";
        previewOutput = "";
    }

    function whenReady(f: var): void {
        if (ready)
            f();
        else
            pending = pending.concat([f]);
    }

    onReadyChanged: {
        if (!ready)
            return;
        const waiting = pending;
        pending = [];
        for (const f of waiting)
            f();
    }

    // `clear`: the outputs' own picks go too
    function commit(file: string, output: string, clear: bool): void {
        if (config.perScreen && output !== "") {
            const next = Object.assign({}, outputs);
            next[output] = file;
            outputs = next;
        } else {
            path = file;
            if (clear)
                outputs = {};
        }
        save();
    }

    function save(): void {
        if (!stateRead || broken)
            return;
        stateFile.setText(JSON.stringify({
            path: path,
            outputs: outputs
        }));
    }

    function probe(file: string, done: var): void {
        probes = probes.concat([
            {
                file: file,
                done: done
            }
        ]);
        if (probes.length === 1)
            probeImage.source = url(file);
    }

    // The first probe finished (`ok`: it loaded); the next one starts
    function probed(ok: bool): void {
        const p = probes[0];
        probes = probes.slice(1);
        probeImage.source = "";
        if (ok)
            p.done();
        else
            console.warn("wallpaper: can't load", p.file, "- nothing changed");
        if (previewHeld && !probes.some(pr => pr.file === previewPath))
            stopPreview();
        if (probes.length > 0)
            probeImage.source = url(probes[0].file);
    }

    // The file's text as picks: { path, outputs }, empty for an empty file,
    // null when it can't be read as such
    function parse(text: string): var {
        if (text.trim() === "")
            return {
                path: "",
                outputs: {}
            };
        let data;
        try {
            data = JSON.parse(text);
        } catch (e) {
            return null;
        }
        if (data === null || typeof data !== "object" || Array.isArray(data))
            return null;
        const p = data.path ?? "";
        const outs = data.outputs ?? {};
        if (typeof p !== "string" || outs === null || typeof outs !== "object" || Array.isArray(outs))
            return null;
        const out = {};
        for (const k of Object.keys(outs)) {
            if (typeof outs[k] === "string" && outs[k] !== "")
                out[k] = outs[k];
        }
        return {
            path: p,
            outputs: out
        };
    }

    function loaded(data: var): void {
        if (data === null) {
            broken = true;
            console.warn("wallpaper:", statePath, "is not a wallpaper state file; picks last until the shell exits, the file stays as it is");
        } else {
            path = data.path;
            outputs = data.outputs;
        }
        stateRead = true;
    }

    // Rebuilds `items` from the model (on the next turn, once per turn)
    // While the folder is (re)read the last list stays, so the picker doesn't
    // flash empty when a file is added
    function relist(): void {
        if (!listed) {
            itemsCurrent = false;
            return;
        }
        const out = [];
        for (let i = 0; dirExists && i < folder.count; i++)
            out.push({
                path: folder.get(i, "filePath"),
                name: folder.get(i, "fileName")
            });
        items = out;
        itemsCurrent = true;
    }

    onListedChanged: {
        if (!listed)
            itemsCurrent = false;
        Qt.callLater(relist);
    }
    onDirChanged: checkDir()
    Component.onCompleted: checkDir()

    // One check at a time; a check that ends after the setting changed again
    // starts the next one
    function checkDir(): void {
        if (dirCheck.running)
            return;
        checkingDir = dir;
        dirCheck.command = ["test", "-d", dir];
        dirCheck.running = true;
    }

    Process {
        id: dirCheck

        onExited: code => {
            if (root.checkingDir !== root.dir) {
                Qt.callLater(root.checkDir);
                return;
            }
            root.dirExists = code === 0;
            root.checkedDir = root.checkingDir;
        }
    }

    FolderListModel {
        id: folder

        folder: root.url(root.dir)
        nameFilters: root.formats.map(f => "*." + f)
        caseSensitive: false
        sortCaseSensitive: false
        showDirs: false

        onCountChanged: Qt.callLater(root.relist)
        onStatusChanged: Qt.callLater(root.relist)
        onDataChanged: Qt.callLater(root.relist)
        onModelReset: Qt.callLater(root.relist)
    }

    // Decodes a pick small, only to see that it loads
    Image {
        id: probeImage

        asynchronous: true
        cache: false
        sourceSize.width: 64
        sourceSize.height: 64
        onStatusChanged: {
            if (root.probes.length === 0 || source.toString() === "")
                return;
            if (status === Image.Ready)
                root.probed(true);
            else if (status === Image.Error)
                root.probed(false);
        }
    }

    // The folder 0700 and an empty file 600 where missing, before FileView
    // reads it (it would create both with the umask's modes on the first write)
    Process {
        running: true
        command: ["sh", "-c", 'umask 077; mkdir -p "$1" && { [ -e "$2" ] || : > "$2"; }', "sh", root.stateDir, root.statePath]
        onExited: code => {
            if (code !== 0)
                console.warn("wallpaper: could not create", root.statePath);
            stateFile.path = root.statePath;
        }
    }

    FileView {
        id: stateFile

        // Only this shell writes it
        watchChanges: false
        printErrors: false
        onLoaded: root.loaded(root.parse(text()))
        onLoadFailed: root.loaded(root.parse(""))
    }

    Timer {
        running: root.moduleOn && root.ready && root.config.rotate === "timed" && root.items.length > 1
        repeat: true
        interval: root.config.interval * 60000
        onTriggered: root.rotate()
    }

    // "login": a random image at the first start in this boot's session.
    // Exit 0: no marker for this boot yet (now written), 1: picked already.
    readonly property bool loginRoll: moduleOn && ready && config.rotate === "login"

    onLoginRollChanged: if (loginRoll)
        loginCheck.running = true

    Process {
        id: loginCheck

        command: ["sh", "-c", 'umask 077; mkdir -p "$1" || exit 2; b=$(cat /proc/sys/kernel/random/boot_id 2>/dev/null); [ -f "$2" ] && [ "$(cat "$2")" = "$b" ] && exit 1; printf "%s\\n" "$b" > "$2" || exit 2', "sh", root.runDir, root.loginMarker]
        onExited: code => {
            if (code === 1)
                return;
            if (code !== 0)
                console.warn("wallpaper: could not write", root.loginMarker, "- the next start picks again");
            root.rotate();
        }
    }
}
