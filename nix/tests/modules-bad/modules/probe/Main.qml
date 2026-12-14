// A runtime Scope whose IPC handlers break the rules (the flake check
// modules-bad): a target that is no string literal, a core target
// (services/Settings.qml) and one another module has too
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root

    readonly property string name: "probe"

    IpcHandler {
        target: root.name
    }
    IpcHandler {
        target: "settings"
    }
    IpcHandler {
        target: "twin"
    }
}
