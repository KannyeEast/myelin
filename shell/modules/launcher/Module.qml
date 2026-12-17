// Launcher: the app search (Apps over the system's desktop entries, ordered
// by how well they match and by AppUsage's frecency), the calculator
// (Calculator with Calc.js, qalc when installed) and the command mode as one
// panel with a dock icon. Apps and commands start through the core's Launch,
// which also starts the links of notifications.
import QtQuick

import qs.registry

ModuleSpec {
    name: "launcher"
    deps: ["qalc", "xdg-terminal-exec", "coreutils", "systemd"]
    settings: [
        Key {
            key: "launcher.enable"
            value: true
            label: "Launcher"
            doc: "the Launcher panel and its dock icon: apps, the calculator and the command mode. `false` "
                + "turns it off: the usage and command-history files are neither read nor written. Links in "
                + "notifications still start, each in its own scope."
        },
        // The pattern is Apps.splitCommand's grammar: words of plain
        // characters, backslash pairs, '...' and "..." (a backslash pair
        // inside), at least one character that isn't a space or a tab
        Key {
            key: "launcher.terminal"
            value: "xdg-terminal-exec"
            pattern: /^(?=[\s\S]*[^ \t])(?:[^'"\\]|\\[\s\S]|'[^']*'|"(?:[^"\\]|\\[\s\S])*")*$/
            hint: "a command, its quotes closed (e.g. foot -e)"
            label: "Terminal"
            doc: "the command an app with `Terminal=true` and a command run with Shift+Enter run in; the "
                + "command is appended. Words split on spaces; quotes group (`'…'` as written, `\"…\"` with "
                + "`\\` before `\"`, `\\`, `` ` `` or `$`), a backslash keeps the next character; no "
                + "variables or `~`. E.g. `\"foot -e\"`, `\"kitty --\"`, `\"alacritty -e\"`."
        },
        Key {
            key: "launcher.calculator"
            value: "prefix"
            oneOf: ["prefix", "auto", "off"]
            label: "Calculator"
            doc: "`\"prefix\"` (`=` typed first switches to the calculator), `\"auto\"` (also any typed "
                + "text that is a calculation, its result above the apps; qalc only in the calculator) or "
                + "`\"off\"` (`=` is plain text)."
        },
        Key {
            key: "launcher.qalc"
            value: true
            label: "qalc"
            doc: "use qalc, when it is on `PATH`, for what the built-in calculator can't read."
        },
        Key {
            key: "launcher.run"
            value: true
            label: "Command mode"
            doc: "the command mode (`$` typed first); off, `$` is plain text (and `launcher.shiftEnter: "
                + "\"run\"` runs nothing)."
        },
        Key {
            key: "launcher.tab"
            value: "mode"
            oneOf: ["mode", "next"]
            label: "Tab"
            doc: "`\"mode\"` (Tab switches between apps, calculator and command, Shift+Tab back) or "
                + "`\"next\"` (Tab and Shift+Tab move the selection like Down and Up)."
        },
        Key {
            key: "launcher.rows"
            value: 8
            min: 1
            integer: true
            label: "Rows"
            doc: "rows the list shows before it scrolls (a whole number, at least 1); the panel's height "
                + "limit still applies."
        },
        Key {
            key: "launcher.frecency"
            value: 14
            step: 1
            min: 1
            unit: "days"
            label: "Launches count half after"
            doc: "days after which a launch counts half as much in the order of the apps (at least 1; see "
                + "Launcher)."
        },
        Key {
            key: "launcher.history"
            value: 20
            min: 0
            integer: true
            label: "Recent commands"
            doc: "commands kept for the command mode's Recent list (a whole number, at least 0); 0 keeps "
                + "none and empties the file, a lower number shortens it at once."
        },
        Key {
            key: "launcher.shiftEnter"
            value: "workspace"
            oneOf: ["workspace", "run"]
            label: "Shift+Enter"
            doc: "Shift+Enter in the app search: `\"workspace\"` (the selected app on a new empty "
                + "workspace) or `\"run\"` (the typed text as a command)."
        },
        Key {
            key: "launcher.escape"
            value: "clear"
            oneOf: ["clear", "close"]
            label: "Escape"
            doc: "`\"clear\"` (Esc empties the field, closes on an empty one) or `\"close\"` (Esc closes "
                + "at once). The clipboard's and the settings page's search fields follow it too (in a "
                + "settings group, Esc on the empty field goes back to the groups first)."
        }
    ]
    panels: [
        PanelSpec {
            name: "launcher"
            title: "Launcher"
            icon: "layoutGrid"
            group: "find"
            order: 10
            view: Qt.resolvedUrl("LauncherView.qml")
        }
    ]
}
