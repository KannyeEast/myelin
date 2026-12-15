pragma Singleton

import QtQuick
import Quickshell

import qs.lib
import qs.services

// Gallery fixture for modules/wallpaper/Wallpapers.qml: the world's folder
// and images (generated ones, Fixture in qs.services); nothing is set or
// saved. It gives Bus the wallpaper itself (the gallery has no Main.qml): the
// context background and the lock screen's.
//
// world.wallpapers: { exists, items: [{ name, image }], current (index of
// the image showing), screens (as the real one's); its dir is the clipboard
// fixture's }
Singleton {
    id: root

    readonly property var data: Fixture.world.wallpapers ?? {}

    readonly property bool dirExists: data.exists ?? true
    readonly property var items: dirExists ? (data.items ?? []).map(i => ({
                path: i.image,
                name: i.name
            })) : []
    readonly property string path: items[data.current ?? 0]?.path ?? ""
    readonly property var screens: data.screens ?? []
    // No picks being checked: a set does nothing here
    readonly property var probes: []

    function expand(p: string): string {
        return p;
    }

    // Same as the real one
    function url(p: string): string {
        return p === "" ? "" : "file://" + p.split("/").map(encodeURIComponent).join("/");
    }

    function pathFor(output: string): string {
        return path;
    }

    function shownFor(output: string): string {
        return path;
    }

    // Same as the real one
    function warnOnce(key: string, text: string): void {
        Log.warnOnce("wallpaper", key, text);
    }

    function set(p: string, output: string): string {
        return "ok";
    }

    function setAll(p: string): string {
        return "ok";
    }

    function step(delta: int, output: string): void {
    }

    function random(output: string): void {
    }

    function preview(p: string, output: string): void {
    }

    function stopPreview(): void {
    }

    WallpaperProvider {}
}
