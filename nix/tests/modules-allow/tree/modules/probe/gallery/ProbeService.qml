pragma Singleton

import Quickshell
import Quickshell.Io

import qs.modules.alpha

// A gallery fixture (the flake check modules-allow): left out of every rule,
// which it would break as a module file (a second ProbeService singleton, an
// import of a module the manifest doesn't need, an IpcHandler outside
// Main.qml, an IPC target the core has)
Singleton {
    IpcHandler {
        target: "island"
    }
}
