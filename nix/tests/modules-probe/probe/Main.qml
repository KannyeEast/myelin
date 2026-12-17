// The probe's runtime (the flake check modules-probe): an IPC target that
// answers with the probe's key, and with the default of bar.right (which
// its bar part joins)
import Quickshell
import Quickshell.Io

import qs.services

Scope {
    IpcHandler {
        target: "probe"

        function ping(): string {
            return Settings.valueAt("probe.answer");
        }

        function right(): string {
            return Settings.defaultAt("bar.right").join(",");
        }
    }
}
