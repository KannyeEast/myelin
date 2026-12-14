import QtQuick

import qs.services

// Gives Bus the wallpaper Wallpapers picked for each output (the lock
// screen's lock.background "wallpaper"), while it exists: Main.qml makes one
// while the module is on.
WallpaperSource {
    id: root

    function urlFor(output: string): string {
        return Wallpapers.url(Wallpapers.pathFor(output));
    }

    Component.onCompleted: Bus.wallpaper = root
}
