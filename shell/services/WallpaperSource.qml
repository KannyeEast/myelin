import QtQuick

// The wallpaper's provider for Bus (Bus.wallpaper): an instance overrides
// urlFor and registers itself (Component.onCompleted: Bus.wallpaper = <it>).
QtObject {
    // The file URL of the wallpaper `output` (an output name) shows; "" for
    // none
    function urlFor(output: string): string {
        return "";
    }
}
