// A valid runtime Scope in the other spellings QML allows: Quickshell and
// Quickshell.Io under qualifiers, a single-quoted target (the flake check
// modules-allow)
import Quickshell as QS
import Quickshell.Io as Io

QS.Scope {
    Io.IpcHandler {
        target: 'alpha'

        function ping(): string {
            return "pong";
        }
    }
}
