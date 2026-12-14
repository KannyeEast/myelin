// The shell.qml of the key reference's generator (docs.py), in the same
// light config as the settings check (config.sh): writes every settings key
// as JSON to the file MYELIN_SETTINGS_DOCS names, then quits: keys (the
// core's Keys from CoreSettings, then each module's, in order: module, key,
// doc, label, unit, advanced, replacedBy, renamed for a Renamed), modules
// (their names), defaults (Settings.defaults, with each module's derived
// <name>.enable) and problems (Settings.schema.problems).
// No braces in this header: quickshell's import scan stops at the first.

import QtQuick
import Quickshell
import Quickshell.Io

import qs.generated
import qs.registry
import qs.services

ShellRoot {
    id: root

    FileView {
        id: result

        path: Quickshell.env("MYELIN_SETTINGS_DOCS")
        blockWrites: true
        printErrors: false
    }

    // One Key as plain data
    function entry(module: string, k: Key): var {
        return {
            module: module,
            key: k.key,
            doc: k.doc,
            label: k.label,
            unit: k.unit,
            advanced: k.advanced,
            replacedBy: k.replacedBy,
            renamed: (k as Renamed) !== null
        };
    }

    function dump(): var {
        let keys = Array.from(CoreSettings.keys).map(k => entry("", k));
        for (const m of Modules.all)
            keys = keys.concat(Array.from(m.settings).map(k => entry(m.name, k)));
        return {
            keys: keys,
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
