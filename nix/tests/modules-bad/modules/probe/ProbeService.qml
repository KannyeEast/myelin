// A singleton whose name another module uses too, with an IPC handler outside
// Main.qml (the flake check modules-bad). Its own module's import is fine, a
// commented one is no import: import qs.modules.probe2
pragma Singleton

import Quickshell
import Quickshell.Io
import qs.modules.probe

Singleton {
    IpcHandler {
        target: "probeservice"
    }
}
