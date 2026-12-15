// The display module's runtime, while it is on: the `brightness` IPC target
// of the brightness keys and their peeks
import Quickshell
import Quickshell.Io

import qs.island
import qs.services

Scope {
    id: root

    // A brightness or keyboard light key peeks with the level it asked for.
    // Changes made elsewhere (another tool, a firmware hotkey) move the
    // sliders but don't peek.
    function peekBrightness(kind: string, device: var): void {
        if (device !== null)
            Peeks.level(kind, {
                level: Brightness.levelOf(device, device.target)
            });
    }

    // myelin ipc call brightness up
    // For the brightness keys: up, down and set <percent> change the
    // displays brightness.keys names (the one on the focused output, or all;
    // with Linked on, that one and the others with it); kbdUp and kbdDown the
    // keyboard light. get lists the levels.
    IpcHandler {
        target: "brightness"

        function up(): void {
            root.peekBrightness("brightness", Brightness.step(1, Compositor.focusedOutput));
        }
        function down(): void {
            root.peekBrightness("brightness", Brightness.step(-1, Compositor.focusedOutput));
        }
        function set(percent: int): void {
            root.peekBrightness("brightness", Brightness.setPercent(percent, Compositor.focusedOutput));
        }
        function kbdUp(): void {
            root.peekBrightness("keyboard", Brightness.stepKeyboard(1));
        }
        function kbdDown(): void {
            root.peekBrightness("keyboard", Brightness.stepKeyboard(-1));
        }
        function get(): string {
            return Brightness.describe();
        }
    }
}
