// The probe's runtime (the flake check modules-probe): an IPC target that
// answers with the probe's key
import Quickshell
import Quickshell.Io

import qs.services

Scope {
    IpcHandler {
        target: "probe"

        function ping(): string {
            return Settings.valueAt("probe.answer");
        }
    }
}
