import QtQuick

// Gives Bus the wallpaper Wallpapers picked for each output (the lock
// screen's lock.background "wallpaper"), while it exists.
WallpaperSource {
    id: root

    function urlFor(output: string): string {
        return Wallpapers.url(Wallpapers.pathFor(output));
    }

    Component.onCompleted: Bus.wallpaper = root
}
