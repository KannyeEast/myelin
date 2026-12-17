// Clipboard: the clipboard history (Clipboard, a watcher the shell runs
// itself with clipboard.sh and cliphist's databases; Clip.js parses and
// searches the entries) and its panel with a dock icon. Turned off, the
// watcher stops and another history tool can take over.
import QtQuick

import qs.registry

ModuleSpec {
    name: "clipboard"
    deps: ["cliphist", "wl-clipboard", "wtype", "coreutils", "grep"]
    settings: [
        Key {
            key: "clipboard.enable"
            value: true
            label: "Clipboard"
            doc: "the clipboard history: its watcher and the Clipboard panel with its dock icon. `false` "
                + "stops the watcher (another history tool can take over); the kept entries stay as they are, "
                + "neither read nor changed."
        },
        Key {
            key: "clipboard.watch"
            value: true
            label: "Watch"
            doc: "the shell stores what is copied (see Clipboard); `false` stores nothing new, the panel "
                + "still shows what is kept."
        },
        Key {
            key: "clipboard.history"
            value: "session"
            oneOf: ["session", "persistent"]
            label: "History"
            doc: "`\"session\"` (until logout, in RAM) or `\"persistent\"` (on disk, across reboots). "
                + "Pinned entries persist either way."
        },
        Key {
            key: "clipboard.max"
            value: 100
            min: 1
            integer: true
            label: "History size"
            doc: "most history entries (at least 1); the oldest go first. A longer history is cut to it at "
                + "the next copy, for good."
        },
        Key {
            key: "clipboard.images"
            value: true
            label: "Images"
            doc: "store copied images (png, jpeg, gif, bmp, tiff; up to 5 MB, a bigger one is kept as a "
                + "row \"Image too large\")."
        },
        Key {
            key: "clipboard.maxImages"
            value: 50
            min: 0
            integer: true
            label: "Most images"
            doc: "most images in the history (0 or more); the oldest go first, also once the images add up "
                + "to more than 256 MiB."
        },
        Key {
            key: "clipboard.onPick"
            value: "paste"
            oneOf: ["paste", "copy"]
            label: "Enter"
            doc: "what Enter and a click do: `\"paste\"` (copy, then paste into the window below) or "
                + "`\"copy\"`; Shift+Enter does the other."
        },
        Key {
            key: "clipboard.pasteKeys"
            value: "shift-insert"
            oneOf: ["shift-insert", "auto", "ctrl-v", "ctrl-shift-v"]
            label: "Paste keys"
            doc: "the keys a paste sends: `\"shift-insert\"` (the entry also goes on the PRIMARY "
                + "selection, which many terminals paste on Shift+Insert; when that fails, the `\"auto\"` "
                + "keys), `\"auto\"` (Ctrl+Shift+V in `terminals`, else Ctrl+V; images always Ctrl+V), "
                + "`\"ctrl-v\"` or `\"ctrl-shift-v\"`. Only `\"shift-insert\"` sets PRIMARY."
        },
        Key {
            key: "clipboard.terminals"
            value: [
                "Alacritty", "kitty", "foot", "footclient", "org.wezfurlong.wezterm",
                "com.mitchellh.ghostty", "org.gnome.Console", "org.gnome.Ptyxis", "org.kde.konsole",
                "konsole", "xterm", "st", "st-256color", "com.raggesilver.BlackBox", "rio"
            ]
            label: "Terminals"
            doc: "app ids (as the compositor reports them, any case) that get Ctrl+Shift+V under "
                + "`pasteKeys` `\"auto\"` (and when Shift+Insert falls back to it). A list you set replaces "
                + "the default list, so copy the defaults you want to keep."
        },
        Key {
            key: "clipboard.pasteDelay"
            value: 100
            min: 0
            max: 2000
            integer: true
            unit: "ms"
            label: "Paste delay"
            doc: "ms between the window getting the keyboard back and the keys (0 to 2000)."
            advanced: true
        },
        Key {
            key: "clipboard.honorClear"
            value: true
            label: "Honour a clear"
            doc: "a program clearing the clipboard removes its copy from the history."
        }
    ]
    panels: [
        PanelSpec {
            name: "clipboard"
            title: "Clipboard"
            icon: "clipboard"
            group: "find"
            order: 20
            view: Qt.resolvedUrl("ClipboardView.qml")
        }
    ]
}
