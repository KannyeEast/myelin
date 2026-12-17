pragma Singleton

import QtQuick
import Quickshell

// What one part of the shell gives another without either naming the
// other. A provider (an instance of WallpaperSource, MediaSource, MicSource
// or NotifySink) registers itself when it is created (Component.onCompleted:
// Bus.wallpaper = <it>); when it is destroyed the property turns null by
// itself and what reads it follows. Readers ask Bus only. Without a
// provider the answers are empty: no wallpaper, nothing playing, no
// microphone in use, and a notification posted goes nowhere.
Singleton {
    // The wallpaper's provider, or null
    property WallpaperSource wallpaper: null
    // The media players' provider, or null
    property MediaSource media: null
    // The microphone's provider, or null
    property MicSource mic: null
    // The notifications' provider, or null
    property NotifySink notifications: null

    // A media player plays
    readonly property bool mediaPlaying: media !== null && media.playing
    // An app records from the microphone and it is to be shown (the bar's
    // mic glyph)
    readonly property bool micShown: mic !== null && mic.shown
    // The apps recording; none without a provider
    readonly property list<string> micApps: mic !== null ? mic.apps : []

    // The file URL of the wallpaper `output` (an output name) shows; "" for
    // none
    function wallpaperFor(output: string): string {
        return wallpaper ? wallpaper.urlFor(output) : "";
    }

    // Posts a notification from the shell itself (the fields:
    // the notifications module's Notifications.post); nothing without a
    // provider (the notifications module off)
    function notify(d: var): void {
        if (notifications)
            notifications.post(d);
    }
}
