import QtQuick
import Quickshell
import Quickshell.Io

import qs.lib

// The Server panel's one HTTP helper, one per HTTP source: get(path, done)
// asks `src.url` + path and calls done({ status, text }) or, when it
// failed, done({ state, note }): "unreachable" (no answer, or none within
// `timeout` ms: aborted), "auth" (401/403, a secret file that can't be read,
// or an answer from another host than the one set: Qt follows redirects and
// would take the Authorization header along, so the source stops asking
// until its settings change), "error" (any other status >= 400). The
// Authorization header is built at each call from the file the settings
// name (`passwordFile` with `user`: Basic; `tokenFile`: Bearer), read then
// and kept nowhere. Bodies and headers are never logged.
Scope {
    id: root

    // The source (ServerModel.normalize): url, user, passwordFile, tokenFile
    required property var src
    property int timeout: 10000
    // An answer came from another host: no more requests
    property bool blocked: false
    property var pending: []

    readonly property string base: (src.url ?? "").replace(/\/+$/, "")
    readonly property string host: hostOf(base)

    function hostOf(url: string): string {
        const m = /^[a-z]+:\/\/(\[[^\]]*\]|[^/:?#]*)/i.exec(url ?? "");
        return m ? m[1].toLowerCase() : "";
    }

    // UTF-8 bytes of `s` in base64 (Qt.btoa(string) is deprecated)
    function base64(s: string): string {
        const bytes = [];
        for (const ch of s) {
            const c = ch.codePointAt(0);
            if (c < 0x80)
                bytes.push(c);
            else if (c < 0x800)
                bytes.push(0xc0 | c >> 6, 0x80 | c & 63);
            else if (c < 0x10000)
                bytes.push(0xe0 | c >> 12, 0x80 | c >> 6 & 63, 0x80 | c & 63);
            else
                bytes.push(0xf0 | c >> 18, 0x80 | c >> 12 & 63, 0x80 | c >> 6 & 63, 0x80 | c & 63);
        }
        const abc = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
        let out = "";
        for (let i = 0; i < bytes.length; i += 3) {
            const n = bytes[i] << 16 | (bytes[i + 1] ?? 0) << 8 | (bytes[i + 2] ?? 0);
            out += abc[n >> 18 & 63] + abc[n >> 12 & 63] + (i + 1 < bytes.length ? abc[n >> 6 & 63] : "=") + (i + 2 < bytes.length ? abc[n & 63] : "=");
        }
        return out;
    }

    // The file's first line, "" when it can't be read
    function secret(path: string): string {
        file.path = Paths.expand(path);
        file.reload();
        const t = file.text() ?? "";
        file.path = "";
        return t.split("\n")[0].replace(/\r$/, "");
    }

    // The header's value: "" for none, null when a file can't be read
    function authorization(): var {
        if (typeof src.tokenFile === "string") {
            const t = secret(src.tokenFile);
            return t === "" ? null : "Bearer " + t;
        }
        if (typeof src.passwordFile === "string") {
            const p = secret(src.passwordFile);
            return p === "" ? null : "Basic " + base64((src.user ?? "") + ":" + p);
        }
        return "";
    }

    function get(path: string, done: var): void {
        if (blocked)
            return done({
                state: "auth",
                note: "Redirected to another host"
            });
        const auth = authorization();
        if (auth === null)
            return done({
                state: "auth",
                note: `Can't read ${typeof src.tokenFile === "string" ? "tokenFile" : "passwordFile"}`
            });
        const x = new XMLHttpRequest();
        const entry = {
            x: x,
            deadline: Date.now() + timeout,
            done: done
        };
        x.onreadystatechange = () => {
            if (x.readyState !== XMLHttpRequest.DONE)
                return;
            x.onreadystatechange = null;
            root.pending = root.pending.filter(e => e !== entry);
            root.answer(x, done);
        };
        x.open("GET", base + path);
        if (auth !== "")
            x.setRequestHeader("Authorization", auth);
        pending = pending.concat([entry]);
        x.send();
    }

    function answer(x: var, done: var): void {
        if (x.status === 0)
            return done({
                state: "unreachable",
                note: "No answer"
            });
        const to = hostOf(x.responseURL ?? "");
        if (to !== "" && to !== host) {
            blocked = true;
            Log.warnOnce("server", `redirect ${src.id}`, `the source "${src.name}" was redirected to another host; not asked again until its settings change`);
            return done({
                state: "auth",
                note: `Redirected to ${to}`
            });
        }
        if (x.status === 401 || x.status === 403)
            return done({
                state: "auth",
                note: "Check user / passwordFile / tokenFile"
            });
        if (x.status >= 400)
            return done({
                state: "error",
                note: `HTTP ${x.status}`
            });
        done({
            status: x.status,
            text: x.responseText
        });
    }

    // Drops a request: its handler first, as abort() calls it at once
    function drop(e: var, why: var): void {
        e.x.onreadystatechange = null;
        e.x.abort();
        if (why !== null)
            e.done(why);
    }

    function abortAll(): void {
        const all = pending;
        pending = [];
        for (const e of all)
            drop(e, null);
    }

    Component.onDestruction: abortAll()

    FileView {
        id: file

        preload: false
        blockAllReads: true
        printErrors: false
    }

    Timer {
        interval: 500
        repeat: true
        running: root.pending.length > 0
        onTriggered: {
            const now = Date.now();
            const late = root.pending.filter(e => e.deadline <= now);
            root.pending = root.pending.filter(e => e.deadline > now);
            for (const e of late)
                root.drop(e, {
                    state: "unreachable",
                    note: "Timed out"
                });
        }
    }
}
