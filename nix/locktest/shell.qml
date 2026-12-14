//@ pragma UseQApplication

import QtQuick
import Quickshell
import Quickshell.Io

import qs.lock
import qs.services

// The lock screen alone, for `nix run .#locktest` (nix/locktest.nix), which
// runs it in a nested niri with no system bus (Lock's logind part stays off:
// no LockedHint, no sleep delay, nothing from the real session). The rest of
// the shell (island, idle, notifications, clipboard, the modules) is not
// started, so lock.background "wallpaper" shows the ground colour here:
// nothing gives Bus a wallpaper.
// LockScreen is the first child, as in the real shell.qml (see LockScreen).
ShellRoot {
    LockScreen {
        mainOutput: ""
    }

    // myelin ipc -p <this config> call locktest lock
    IpcHandler {
        target: "locktest"

        function lock(): void {
            Lock.lock();
        }
        function state(): string {
            return JSON.stringify({
                wanted: Lock.wanted,
                active: Lock.active,
                secure: Lock.secure,
                state: Lock.state
            });
        }
        // What a saved file does to a running shell: a hot reload, which has
        // to keep the lock
        function reload(): void {
            Quickshell.reload(false);
        }
    }
}
