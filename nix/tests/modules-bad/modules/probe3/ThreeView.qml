// probe3's panel view, with an IPC handler, which lives while its module is
// off (the flake check modules-bad)
import QtQuick
import Quickshell.Io

Item {
    IpcHandler {
        target: "threeview"
    }
}
