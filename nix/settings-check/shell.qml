// The config of the Nix build's settings check (nix/settings-check.nix):
// only services/Settings.qml, the registry (registry/, generated/ and the
// modules' manifests) from the package and this file, so no other service
// starts (no D-Bus, no Wayland, no tools). Reads the
// file named by MYELIN_SETTINGS_CHECK, writes the line "checked" and then
// Settings.problems() of it, one per line, to MYELIN_SETTINGS_RESULT, then
// quits.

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

    function problems(): var {
        let parsed;
        try {
            parsed = JSON.parse(input.text());
        } catch (e) {
            return [`not valid JSON (${e.message})`];
        }
        return Settings.problems(parsed);
    }

    // Quitting from Component.onCompleted does nothing; a Timer's tick does
    Timer {
        interval: 0
        running: true
        onTriggered: {
            const found = root.problems();
            result.setText(["checked"].concat(found).map(p => p + "\n").join(""));
            Qt.quit();
        }
    }
}
