pragma Singleton

import QtQuick
import Quickshell
import qs.lib

// GNOME's style and accent colour, for theme.source "gnome": the keys
// color-scheme and accent-color of org.gnome.desktop.interface, read with the
// dconf tool (it comes with the package) while that source is on: once when
// it turns on, then on every change `dconf watch` reports. No GNOME session,
// schema or GIO module is needed: `dconf read` reads the user's database
// itself, and changes (GNOME Settings, `gsettings set`, `dconf write`) reach
// `dconf watch` over the session bus from dconf's own service. Without dconf
// or with a key unset: dark, blue.
Singleton {
    id: root

    // The keys' values as dconf has them ("prefer-dark", "purple"); "" when
    // unset or not read. What they mean (style, accent, fallbacks) is
    // Theme's.
    property string colorScheme: ""
    property string accentColor: ""

    readonly property string dir: "/org/gnome/desktop/interface/"
    // Settings is read once the singletons exist (a binding at creation can
    // still see it undefined)
    property bool started: false
    readonly property bool active: started && Settings.theme.source === "gnome"

    Component.onCompleted: Qt.callLater(() => root.started = true)

    onActiveChanged: if (active)
        readKeys()

    function readKeys(): void {
        schemeRead.run();
        accentRead.run();
    }

    // A GVariant string as dconf prints it ('prefer-dark'); "" for anything
    // else (no output: the key is unset)
    function parse(text: string): string {
        const m = text.trim().match(/^'([^']*)'$/);
        return m ? m[1] : "";
    }

    function assign(key: string, value: string): void {
        if (key === dir + "color-scheme")
            colorScheme = value;
        else if (key === dir + "accent-color")
            accentColor = value;
    }

    // A read's result. -1: dconf could not be run (the watch warns about
    // that); another code: dconf ran but failed (an unreadable database),
    // the key counts as unset.
    function readDone(key: string, code: int, out: string): void {
        if (code === -1)
            return;
        assign(dir + key, parse(out));
        if (code !== 0)
            Log.warnOnce("gnome theme", "read", `dconf read failed (exit code ${code}); unread keys count as unset (dark, blue)`);
    }

    Job {
        id: schemeRead

        command: ["dconf", "read", root.dir + "color-scheme"]
        onFinished: (code, out) => root.readDone("color-scheme", code, out)
    }

    Job {
        id: accentRead

        command: ["dconf", "read", root.dir + "accent-color"]
        onFinished: (code, out) => root.readDone("accent-color", code, out)
    }

    // `dconf watch` prints each changed key's path, then its new value
    // indented by two spaces ("unset" after a reset), then an empty line. A
    // path ending in "/" is a whole folder that changed (`dconf reset -f`,
    // a database replaced): both keys are read again.
    function watchLine(line: string): void {
        if (line === "")
            return;
        if (line.startsWith("  ")) {
            const v = line.trim();
            assign(watch.key, v === "unset" ? "" : parse(v));
            watch.key = "";
        } else if (line.endsWith("/")) {
            watch.key = "";
            readKeys();
        } else {
            watch.key = line;
        }
    }

    // When it exits (its session bus gone): the keys are read again and the
    // watch starts again 10 s later, for as long as it takes. Without dconf
    // to run (not on PATH): no retries, dark and blue.
    Supervised {
        id: watch

        // The key the next value line belongs to
        property string key: ""

        command: ["dconf", "watch", root.dir]
        wanted: root.active
        backoff: [10000]

        onLine: text => root.watchLine(text)
        onRetrying: root.readKeys()
        onFailedStart: console.warn("gnome theme: dconf could not be started (not on PATH?); using dark and blue")
        onCrashed: Log.warnOnce("gnome theme", "watch", "dconf watch stopped; retrying every 10 s (changes made meanwhile show on the next try)")
    }
}
