// The stand-in's runtime (the flake checks modules-states*): an IPC target
// that exists only while the module is on
import Quickshell
import Quickshell.Io

Scope {
    IpcHandler {
        target: "network"

        function ping(): string {
            return "pong";
        }
    }
}
