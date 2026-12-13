pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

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
    // A warning per kind of failure, not per retry
    property bool warnedRead: false
    property bool warnedWatch: false

    Component.onCompleted: Qt.callLater(() => root.started = true)

    onActiveChanged: {
        retry.stop();
        if (active)
            readKeys();
        watch.running = active;
    }

    function readKeys(): void {
        schemeRead.running = true;
        accentRead.running = true;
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

    // dconf ran but failed (an unreadable database): the key counts as unset
    function readFailed(code: int): void {
        if (!warnedRead)
            console.warn(`gnome theme: dconf read failed (exit code ${code}); unread keys count as unset (dark, blue)`);
        warnedRead = true;
    }

    Process {
        id: schemeRead

        command: ["dconf", "read", root.dir + "color-scheme"]
        stdout: StdioCollector {
            onStreamFinished: root.colorScheme = root.parse(text)
        }
        onExited: code => {
            if (code !== 0)
                root.readFailed(code);
        }
    }

    Process {
        id: accentRead

        command: ["dconf", "read", root.dir + "accent-color"]
        stdout: StdioCollector {
            onStreamFinished: root.accentColor = root.parse(text)
        }
        onExited: code => {
            if (code !== 0)
                root.readFailed(code);
        }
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

    Process {
        id: watch

        // The key the next value line belongs to
        property string key: ""
        // This run started (false: dconf could not be run at all)
        property bool began: false

        command: ["dconf", "watch", root.dir]
        // SplitParser hands the empty line over glued to the front of the
        // next one ("\n/org/..."): split again
        stdout: SplitParser {
            onRead: text => {
                for (const line of text.split("\n"))
                    root.watchLine(line);
            }
        }
        onStarted: began = true
        onRunningChanged: {
            if (running || !root.active)
                return;
            // No dconf to run (not on PATH): no retries, dark and blue
            if (!began) {
                console.warn("gnome theme: dconf could not be started (not on PATH?); using dark and blue");
                return;
            }
            began = false;
            // Exited (its session bus gone): read again and watch again a
            // little later
            if (!root.warnedWatch)
                console.warn("gnome theme: dconf watch stopped; retrying every 10 s (changes made meanwhile show on the next try)");
            root.warnedWatch = true;
            retry.start();
        }
    }

    Timer {
        id: retry

        interval: 10000
        onTriggered: {
            if (!root.active)
                return;
            root.readKeys();
            watch.running = true;
        }
    }
}
