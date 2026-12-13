pragma Singleton
pragma ComponentBehavior: Bound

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
// A launch with `watch` (the launcher's apps and commands; not links from
// notifications) is started by a short-lived `sh` watcher instead, which
// runs outside the scope (in the shell's own cgroup): it starts the command
// line in the background, checks every 100 ms for 2 s whether it still
// runs, and if it ended by then takes its exit status; a command still
// running after 2 s is left alone (the watcher exits 0). An exit status
// other than 0 emits `failed`. With systemd-run's --scope the background
// process is the program itself (systemd-run execs it), so its status is the
// program's. The watcher's `env` (with --default-signal) and `sleep` are
// coreutils' from the package's wrapper PATH, found once at start (`tools`
// below), not whatever the launched program's PATH holds. A typed command's
// output goes to the journal (`systemd-cat -t myelin-run`, when it is on PATH
// and the command doesn't run in a terminal).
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
    property string systemdCat: ""
    // The watcher's tools, absolute once found (bare names until then)
    property string envTool: "env"
    property string sleepTool: "sleep"
    property bool warnedNoScope: false

    // How long a watched launch is watched, in ms (polled every 100 ms)
    readonly property int watchMs: 2000

    // A watched launch ended within watchMs with an exit status other than
    // 0. kind: the launch's `watch` ("app": it couldn't start; "command": a
    // typed command, `code` is its exit status); keep: the launch's `keep`
    signal failed(name: string, icon: string, code: int, kind: string, keep: bool)

    readonly property string home: Quickshell.env("HOME") ?? "/"

    // Runs `command` (a list: program and arguments). `opts`:
    // - id: the desktop id, for the scope's name ("run", "xdg-open" for the
    //   shell's own launches)
    // - name: the scope's description (the app's name)
    // - workingDirectory: where it starts; $HOME when empty
    // - terminal: run it inside launcher.terminal
    // - journal: its output goes to the journal (systemd-cat), not nowhere
    // - watch: "app" or "command": watched for a failed start (see above),
    //   with `icon` (an icon name or file) for the `failed` signal
    // - keep: false for a command typed with a leading space: its command
    //   line stays out of the log (give it a `name` that doesn't hold it, as
    //   the scope's description goes to the journal)
    function run(command: var, opts: var): void {
        const o = opts ?? {};
        const argv = buildCommand(Array.from(command), o);
        if (argv.length === 0)
            return;
        console.info("launch:", o.keep === false ? `${o.name ?? ""} (not logged: typed with a leading space)` : JSON.stringify(argv));
        if (!o.watch) {
            Quickshell.execDetached({
                command: argv,
                workingDirectory: o.workingDirectory || home,
                environment: environment()
            });
            return;
        }
        watcher.createObject(root, {
            command: ["sh", "-c", watchScript, "sh", envTool, sleepTool, String(Math.ceil(watchMs / 100))].concat(argv),
            workingDirectory: o.workingDirectory || home,
            environment: environment(),
            name: o.name ?? "",
            icon: o.icon ?? "",
            kind: o.watch,
            keep: o.keep !== false,
            running: true
        });
    }

    // The watcher: $1 env, $2 sleep, $3 polls of 100 ms, then the command
    // line. A background job of a non-interactive sh ignores SIGINT and
    // SIGQUIT; env gives them back their default.
    readonly property string watchScript: 'e=$1; s=$2; n=$3; shift 3; "$e" --default-signal=INT,QUIT "$@" </dev/null >/dev/null 2>&1 & pid=$!; while [ "$n" -gt 0 ]; do "$s" 0.1; if ! kill -0 "$pid" 2>/dev/null; then wait "$pid"; exit $?; fi; n=$((n - 1)); done; exit 0'

    Component {
        id: watcher

        Process {
            id: watch

            property string name
            property string icon
            property string kind
            property bool keep

            onExited: code => {
                if (code !== 0) {
                    console.warn(`launch: ${watch.name} ended within ${root.watchMs} ms with status ${code}`);
                    root.failed(watch.name, watch.icon, code, watch.kind, watch.keep);
                }
                watch.destroy();
            }
        }
    }

    // The full command line run() starts (also for tests)
    function buildCommand(command: var, o: var): var {
        if (command.length === 0)
            return [];
        let argv = o.terminal ? terminal().concat(command) : o.journal && systemdCat !== "" ? [systemdCat, "-t", "myelin-run"].concat(command) : command;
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
        command: ["sh", "-c", "for t in systemd-run systemd-cat qalc xdg-terminal-exec env sleep; do command -v \"$t\"; done; true"]
        stdout: StdioCollector {
            onStreamFinished: {
                const found = {};
                for (const line of text.split("\n")) {
                    if (line.startsWith("/"))
                        found[line.substring(line.lastIndexOf("/") + 1)] = line;
                }
                root.systemdRun = found["systemd-run"] ?? "";
                root.systemdCat = found["systemd-cat"] ?? "";
                root.envTool = found["env"] ?? "env";
                root.sleepTool = found["sleep"] ?? "sleep";
                root.hasQalc = "qalc" in found;
                root.hasTerminalExec = "xdg-terminal-exec" in found;
                root.checked = true;
            }
        }
    }
}
