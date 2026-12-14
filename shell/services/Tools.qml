pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

import qs.generated

// The commands the shell's features run, from the dependency table
// (packaging/deps.json, listed in generated/Deps.qml): each is looked up on
// PATH once at start, with one `sh` running `command -v`. A tool with a
// command missing gets one warning naming the feature it takes away (the
// table's `without`); a required one says so. Features ask available(cmd)
// (there, or not looked up yet) or path(cmd) (found: its path, else "").
Singleton {
    id: root

    // The lookup ran
    property bool checked: false
    // Each command found, by name: its absolute path
    property var found: ({})

    // A command of the table is on PATH. True until the lookup ran, so a
    // feature doesn't drop out for a moment at start; false for a command
    // the table doesn't list.
    function available(cmd: string): bool {
        return !checked || cmd in found;
    }

    // A command's absolute path, or "" (also until the lookup ran)
    function path(cmd: string): string {
        return found[cmd] ?? "";
    }

    readonly property var commands: Deps.tools.reduce((all, t) => all.concat(t.cmds), [])

    Process {
        running: true
        command: ["sh", "-c", 'for c; do command -v "$c"; done; true', "sh"].concat(root.commands)
        stdout: StdioCollector {
            onStreamFinished: {
                const found = {};
                for (const line of text.split("\n")) {
                    if (line.startsWith("/"))
                        found[line.substring(line.lastIndexOf("/") + 1)] = line;
                }
                root.found = found;
                root.checked = true;
                for (const t of Deps.tools) {
                    const missing = t.cmds.filter(c => !(c in found));
                    if (missing.length > 0)
                        console.warn(`tools: ${missing.join(", ")} not found on PATH (${t.need === "required" ? "required" : "optional"}, ${t.id}): ${t.without}`);
                }
            }
        }
    }
}
