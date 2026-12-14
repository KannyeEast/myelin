// The config of the Nix build's settings check (nix/settings-check.nix):
// only services/Settings.qml, the registry (registry/, generated/Modules.qml
// and the modules' manifests) from the package and this file, so no other service
// starts (no D-Bus, no Wayland, no tools). Reads the
// file named by MYELIN_SETTINGS_CHECK, writes the line "checked" and then,
// one per line, to MYELIN_SETTINGS_RESULT: "module: " and each problem of
// the keys (Settings.schema.problems: a module's, or the core's, which has
// none), "problem: " and each of
// Settings.problems() of the file, "warning: " and each of
// Settings.warnings() (names left out of id lists); then quits.

import QtQuick
import Quickshell
import Quickshell.Io

import qs.services

ShellRoot {
    id: root

    FileView {
        id: input

        path: Quickshell.env("MYELIN_SETTINGS_CHECK")
        blockLoading: true
    }

    FileView {
        id: result

        path: Quickshell.env("MYELIN_SETTINGS_RESULT")
        blockWrites: true
        printErrors: false
    }

    function lines(): var {
        const out = Settings.schema.problems.map(p => "module: " + p);
        let parsed;
        try {
            parsed = JSON.parse(input.text());
        } catch (e) {
            return out.concat([`problem: not valid JSON (${e.message})`]);
        }
        return out.concat(Settings.problems(parsed).map(p => "problem: " + p), Settings.warnings(parsed).map(p => "warning: " + p));
    }

    // Quitting from Component.onCompleted does nothing; a Timer's tick does
    Timer {
        interval: 0
        running: true
        onTriggered: {
            result.setText(["checked"].concat(root.lines()).map(p => p + "\n").join(""));
            Qt.quit();
        }
    }
}
