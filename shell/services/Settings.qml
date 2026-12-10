pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Runtime settings from $XDG_CONFIG_HOME/myelin/settings.json (else
// ~/.config/myelin/settings.json), reloaded on change.
//
// Layers, later ones win: the defaults below < the file < overrides from the
// settings page (in ~/.local/state/myelin/, not built yet). All three use the
// same keys. The file is optional and may set only some keys; every key has a
// default here. A value of the wrong type, an invalid colour or an unknown key
// is reported with a warning and the default is used instead.
Singleton {
    id: root

    // Only keys that something uses go in; a feature adds its keys when it lands.
    readonly property var defaults: ({
            outputs: {
                // Output name (e.g. "DP-1") or a part of the model name of the
                // monitor that carries the island. Empty: the largest monitor.
                main: ""
            },
            palette: {
                background: "#0c0c12",
                surface: "#1c1e27",
                selection: "#323947",
                muted: "#3f4757",
                text: "#a5b6cf",
                textBright: "#e6e8ee",
                accent: "#8aa2ff",
                urgent: "#ff6b7a",
                green: "#95d3af",
                yellow: "#f1d8a5",
                magenta: "#c79bf0",
                cyan: "#98d3ee"
            },
            fonts: {
                ui: "sans-serif",
                uiSize: 11,
                mono: "monospace",
                monoSize: 11
            },
            bluetooth: {
                // The shell is BlueZ's pairing agent (PIN, passkey, confirm,
                // incoming pairing). Off for a system that runs its own agent.
                agent: true
            },
            island: {
                // A state opened on purpose (keybind, dock click) closes this
                // many ms after the pointer left it, unless a text field is open
                closeDelay: 3000,
                // How long a peek (the compact view of one event) stays, in ms
                peek: {
                    volume: 1500,
                    media: 4000,
                    notification: 5000
                }
            }
        })

    // What the file set, as parsed (for the settings page later)
    property var file: ({})
    // The defaults with the file's valid values merged over them
    property var values: merge(defaults, {}, "")

    readonly property string mainOutput: values.outputs.main
    readonly property var palette: values.palette
    readonly property var fonts: values.fonts
    readonly property bool bluetoothAgent: values.bluetooth.agent
    readonly property int islandCloseDelay: values.island.closeDelay
    readonly property var peekDurations: values.island.peek

    readonly property string path: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/myelin/settings.json"

    function kind(v: var): string {
        return v === null ? "null" : Array.isArray(v) ? "array" : typeof v;
    }

    // Merges `over` into a fresh copy of `def`, key by key: objects merge,
    // anything else replaces. `prefix` is the key path for warnings.
    function merge(def: var, over: var, prefix: string): var {
        for (const k of Object.keys(over)) {
            if (!(k in def))
                console.warn(`settings: unknown key ${prefix}${k}, ignored`);
        }
        const out = {};
        for (const k of Object.keys(def)) {
            const key = prefix + k;
            const d = def[k];
            const v = over[k];
            if (v === undefined) {
                out[k] = kind(d) === "object" ? merge(d, {}, key + ".") : d;
            } else if (kind(v) !== kind(d)) {
                console.warn(`settings: ${key} should be ${kind(d)}, not ${kind(v)}; using the default`);
                out[k] = kind(d) === "object" ? merge(d, {}, key + ".") : d;
            } else if (kind(d) === "object") {
                out[k] = merge(d, v, key + ".");
            } else if (prefix === "palette." && !isColor(v)) {
                console.warn(`settings: ${key} is not a colour: ${v}; using the default`);
                out[k] = d;
            } else {
                out[k] = v;
            }
        }
        return out;
    }

    function isColor(v: string): bool {
        try {
            Qt.color(v);
            return true;
        } catch (e) {
            return false;
        }
    }

    function load(text: string): void {
        let parsed;
        try {
            parsed = JSON.parse(text);
        } catch (e) {
            // Also an empty file, which an editor may leave for a moment while saving
            console.warn(`settings: ${path} is not valid JSON (${e.message}); keeping the last good settings`);
            return;
        }
        if (kind(parsed) !== "object") {
            console.warn(`settings: ${path} should hold an object, not ${kind(parsed)}; keeping the last good settings`);
            return;
        }
        file = parsed;
        values = merge(defaults, parsed, "");
    }

    FileView {
        id: view

        path: root.path
        // The first read (below) blocks, so the first frame already has the
        // file's values and the main output does not switch after start.
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.load(text())
        // Missing or deleted file: the defaults, without a warning
        onLoadFailed: {
            root.file = {};
            root.values = root.merge(root.defaults, {}, "");
        }
    }

    Component.onCompleted: view.text()

    // myelin ipc call settings reload
    // Re-reads the file, for changes the file watch misses (a replaced symlink,
    // or a folder created after the shell started).
    IpcHandler {
        target: "settings"

        function reload(): void {
            view.reload();
        }
    }
}
