// The shell.qml of the key reference's generator (docs.py), in the same
// light config as the settings check (config.sh): writes every settings key
// as JSON to the file MYELIN_SETTINGS_DOCS names, then quits: entries
// (Settings.entries: the core's keys, then each module's with its derived
// <name>.enable first; module, key, label, doc, unit, step, advanced,
// fileOnly), modules (their names), defaults (Settings.defaults) and
// problems (Settings.schema.problems).
// No braces in this header: quickshell's import scan stops at the first.

import QtQuick
import Quickshell
import Quickshell.Io

import qs.generated
import qs.services

ShellRoot {
    id: root

    FileView {
        id: result

        path: Quickshell.env("MYELIN_SETTINGS_DOCS")
        blockWrites: true
        printErrors: false
    }

    function dump(): var {
        return {
            entries: Settings.entries,
            modules: Array.from(Modules.all).map(m => m.name),
            defaults: Settings.defaults,
            problems: Settings.schema.problems
        };
    }

    // Quitting from Component.onCompleted does nothing; a Timer's tick does
    Timer {
        interval: 0
        running: true
        onTriggered: {
            result.setText(JSON.stringify(root.dump()));
            Qt.quit();
        }
    }
}
