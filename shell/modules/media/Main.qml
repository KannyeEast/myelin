// The media module's runtime, while it is on: Bus's media provider and the
// `media` IPC target
import Quickshell
import Quickshell.Io

Scope {
    // Whether a player plays, for Bus (idle.inhibitWhenPlaying)
    MediaProvider {}

    // myelin ipc call media toggle
    // Acts on the media view's current player (Media.player, the chooser's
    // pick), for media keys that should follow it; playerctl keeps its own.
    IpcHandler {
        target: "media"

        function toggle(): void {
            Media.togglePlaying();
        }
        function next(): void {
            Media.next();
        }
        function previous(): void {
            Media.previous();
        }
    }
}
