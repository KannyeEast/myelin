// The media module's runtime, while it is on: Bus's media provider and the
// `media` IPC target
import Quickshell
import Quickshell.Io

Scope {
    // Whether a player plays, for Bus (idle.inhibitWhenPlaying)
    MediaProvider {}

    // myelin ipc call media toggle
    // Acts on the current player (Media.player: the one last used or
    // started), for media keys that should follow the media view; each call
    // is a use. playerctl keeps its own choice.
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
