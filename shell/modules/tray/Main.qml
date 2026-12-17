// The tray module's runtime, while it is on: the `tray` IPC target
import Quickshell
import Quickshell.Io

Scope {
    // myelin ipc call tray list
    // One line per tray item, "id<TAB>title" (hidden ones too), the names
    // tray.hide takes.
    IpcHandler {
        target: "tray"

        function list(): string {
            return Tray.list();
        }
    }
}
