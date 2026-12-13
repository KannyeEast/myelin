pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Starts apps and commands for the launcher and for links in notifications.
//
// A child started straight from the shell stays in myelin.service's cgroup, so
// `systemctl --user restart myelin` (or a crash) would take it down. With
// launcher.scope on (the default) each launch runs through
// `systemd-run --user --scope` in a scope of its own under app.slice, named
// app-myelin-<desktop id>-<random>.scope as systemd's desktop environment
// conventions ask. Without systemd-run on PATH it starts as a plain detached
// child (with a warning).
//
// The launched program gets the environment the shell was started with, minus
// what the package's wrapper added for the shell itself: nix/package.nix saves
// QT_PLUGIN_PATH, NIXPKGS_QT6_QML_IMPORT_PATH, QML_IMPORT_PATH, XDG_DATA_DIRS,
// PATH and FONTCONFIG_FILE as MYELIN_ORIG_<name> (and MYELIN_ORIG=1) before
// its own and Quickshell's wrapper prefix or set them; each is put back here,
// or unset where it was unset. Without those (a run from source) the variables stay as they
// are. QS_CONFIG_PATH, which selects the shell's own config, is always
// removed: a Quickshell app started from here would load myelin instead.
//
// Every launch is logged (console.info) with its command line.
Singleton {
    id: root

    // The variables nix/package.nix saves before its wrappers prefix or set
    // them (FONTCONFIG_FILE: the shell's own fonts.conf with its fonts)
    readonly property list<string> wrapped: ["QT_PLUGIN_PATH", "NIXPKGS_QT6_QML_IMPORT_PATH", "QML_IMPORT_PATH", "XDG_DATA_DIRS", "PATH", "FONTCONFIG_FILE"]

    // Tools on PATH, found once at start (`tools` below). Until then the
    // launch assumes systemd-run is there.
    property bool checked: false
    property string systemdRun: "systemd-run"
    property bool hasQalc: false
    property bool hasTerminalExec: false
    property bool warnedNoScope: false

    readonly property string home: Quickshell.env("HOME") ?? "/"

    // Runs `command` (a list: program and arguments). `opts`:
    // - id: the desktop id, for the scope's name ("run", "xdg-open" for the
    //   shell's own launches)
    // - name: the scope's description (the app's name)
    // - workingDirectory: where it starts; $HOME when empty
    // - terminal: run it inside launcher.terminal
    function run(command: var, opts: var): void {
        const o = opts ?? {};
        const argv = buildCommand(Array.from(command), o);
        if (argv.length === 0)
            return;
        console.info("launch:", JSON.stringify(argv));
        Quickshell.execDetached({
            command: argv,
            workingDirectory: o.workingDirectory || home,
            environment: environment()
        });
    }

    // The full command line run() starts (also for tests)
    function buildCommand(command: var, o: var): var {
        if (command.length === 0)
            return [];
        let argv = o.terminal ? terminal().concat(command) : command;
        if (!Settings.launcher.scope)
            return argv;
        if (systemdRun === "") {
            if (!warnedNoScope)
                console.warn("launch: systemd-run not found; apps start as the shell's children and end with it");
            warnedNoScope = true;
            return argv;
        }
        const unit = `app-myelin-${escapeUnit(o.id || "run")}-${randomSuffix()}.scope`;
        const scope = [systemdRun, "--user", "--scope", "--quiet", "--collect", "--expand-environment=no", "--slice=app.slice"];
        // systemd refuses a unit name over 255 characters: let it pick one
        if (unit.length <= 255)
            scope.push(`--unit=${unit}`);
        if (o.name)
            scope.push(`--description=${o.name}`);
        return scope.concat(["--"], argv);
    }

    function terminal(): var {
        const t = Settings.launcher.terminal;
        if (checked && t[0] === "xdg-terminal-exec" && !hasTerminalExec)
            console.warn("launch: xdg-terminal-exec not found; install it or set launcher.terminal");
        return Array.from(t);
    }

    // Changes to the shell's environment for a launched program (null unsets)
    function environment(): var {
        const env = {
            QS_CONFIG_PATH: null,
            MYELIN_ORIG: null
        };
        const saved = Quickshell.env("MYELIN_ORIG") !== null;
        for (const name of wrapped) {
            if (saved)
                env[name] = Quickshell.env("MYELIN_ORIG_" + name);
            env["MYELIN_ORIG_" + name] = null;
        }
        return env;
    }

    // systemd's escaping of a string for a unit name (systemd.unit(5),
    // "String Escaping for Inclusion in Unit Names"): ASCII letters, digits,
    // ":", "_" and "." stay, "/" becomes "-", every other byte becomes \xNN
    // (UTF-8), and so does a leading ".".
    function escapeUnit(s: string): string {
        let out = "";
        for (const ch of s) {
            const code = ch.codePointAt(0);
            if (/[A-Za-z0-9:_.]/.test(ch))
                out += ch;
            else if (ch === "/")
                out += "-";
            else if (code < 0x80)
                out += "\\x" + code.toString(16).padStart(2, "0");
            else
                out += utf8Escaped(ch);
        }
        return out.startsWith(".") ? "\\x2e" + out.substring(1) : out;
    }

    function utf8Escaped(ch: string): string {
        try {
            return encodeURIComponent(ch).replace(/%([0-9A-F]{2})/g, (m, hex) => "\\x" + hex.toLowerCase());
        } catch (e) {
            // A lone surrogate has no UTF-8 form
            return "\\x3f";
        }
    }

    function randomSuffix(): string {
        return Date.now().toString(36) + Math.floor(Math.random() * 0x100000).toString(36);
    }

    // Which of the tools are on PATH (one path per line for each one found)
    Process {
        running: true
        command: ["sh", "-c", "for t in systemd-run qalc xdg-terminal-exec; do command -v \"$t\"; done; true"]
        stdout: StdioCollector {
            onStreamFinished: {
                const found = {};
                for (const line of text.split("\n")) {
                    if (line.startsWith("/"))
                        found[line.substring(line.lastIndexOf("/") + 1)] = line;
                }
                root.systemdRun = found["systemd-run"] ?? "";
                root.hasQalc = "qalc" in found;
                root.hasTerminalExec = "xdg-terminal-exec" in found;
                root.checked = true;
            }
        }
    }
}
