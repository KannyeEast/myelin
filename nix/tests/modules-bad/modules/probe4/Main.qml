// Regular expressions with quotes, `/*` or `/` in them around IPC handlers
// whose targets are the core's, so each must be read (the flake check
// modules-bad): one where gen.py takes no regular expression (after `=>`:
// its quote ends at the end of the line), one before a handler, one inside a
// handler before its target, one after `return` holding `/*` (no comment) and
// one with `/` in a class
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    readonly property var quoted: s => /'/.test(s)

    function clean(s: string): string {
        return s.replace(/"/g, "");
    }

    IpcHandler {
        target: "idle"
    }
    IpcHandler {
        target: "notifications"
    }
    IpcHandler {
        function tidy(s: string): string {
            return s.replace(/'/g, "");
        }

        target: "lock"
    }

    function slashed(s: string): bool {
        return /\/*$/.test(s);
    }

    IpcHandler {
        target: "island"
    }
    // A `/` inside [...] doesn't end it
    IpcHandler { readonly property bool slash: /[/"]/.test(""); target: "tray" }
}
