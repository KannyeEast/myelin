// A runtime Scope whose root is no Scope, with handlers under a qualifier:
// a target another module has too and one of shell.qml's (the flake check
// modules-bad)
import QtQuick
import Quickshell.Io as Io

Item {
    Io.IpcHandler {
        target: "twin"
    }
    Io.IpcHandler {
        target: 'island'
    }
}
