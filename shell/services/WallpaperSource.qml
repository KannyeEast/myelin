import QtQuick

// The wallpaper's provider for Bus (Bus.wallpaper): an instance overrides
// urlFor and registers itself (how: Bus).
QtObject {
    // The file URL of the wallpaper `output` (an output name) shows; "" for
    // none
    function urlFor(output: string): string {
        return "";
    }
}
