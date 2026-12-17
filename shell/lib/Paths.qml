pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Where myelin keeps its files, and the folder and files made private
// before the first read. Every layer may use it; its imports follow the
// rule of shell/lib/ (README, "Controls and patterns").
Singleton {
    id: root

    // The state folder: $XDG_STATE_HOME/myelin, else ~/.local/state/myelin
    readonly property string state: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/myelin"

    // A path a user wrote, with "~" and "~/…" as the home folder
    function expand(p: string): string {
        const home = Quickshell.env("HOME") ?? "";
        return p === "~" ? home : p.startsWith("~/") ? home + p.substring(1) : p;
    }

    // Makes the folder `dir` (0700) and each of `files` (paths, empty, 600)
    // where missing, then calls done(code): 0 when all are there, else the
    // shell's exit code. FileView would create a missing file only on its
    // first write, with the umask's modes. Each call runs its own process,
    // so calls in the same turn don't cut each other short.
    function prepare(dir: string, files: var, done: var): void {
        const job = preparer.createObject(root, {
            done: done
        }) as Process;
        job.command = ["sh", "-c", 'umask 077; mkdir -p "$1" || exit 1; shift; for f; do [ -e "$f" ] || : > "$f" || exit 1; done', "sh", dir].concat(files);
        job.running = true;
    }

    Component {
        id: preparer

        Process {
            id: job

            property var done

            onExited: code => {
                job.done(code);
                job.destroy();
            }
        }
    }
}
