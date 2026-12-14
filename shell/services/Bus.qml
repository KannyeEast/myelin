pragma Singleton

import QtQuick
import Quickshell

// What one part of the shell gives another without either naming the
// other. A provider (an instance of WallpaperSource or MediaSource)
// registers itself when it is created (Component.onCompleted: Bus.wallpaper
// = <it>); when it is destroyed the property turns null by itself and what
// reads it follows. Readers ask Bus only. Without a provider the answers are
// empty: no wallpaper, nothing playing.
Singleton {
    // The wallpaper's provider, or null
    property WallpaperSource wallpaper: null
    // The media players' provider, or null
    property MediaSource media: null

    // A media player plays
    readonly property bool mediaPlaying: media !== null && media.playing

    // The file URL of the wallpaper `output` (an output name) shows; "" for
    // none
    function wallpaperFor(output: string): string {
        return wallpaper ? wallpaper.urlFor(output) : "";
    }
}
