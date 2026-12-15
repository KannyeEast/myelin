// The wallpaper module's runtime, while it is on: the wallpaper on every
// monitor, its provider for Bus (the lock screen's background) and the
// `wallpaper` IPC target

// Bound: the Variants delegate takes modelData as a required property
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io

import qs.island
import qs.services

Scope {
    Variants {
        model: Quickshell.screens

        WallpaperWindow {
            required property var modelData
            screen: modelData
        }
    }

    // Each monitor's wallpaper, for Bus (the lock screen's background)
    WallpaperProvider {}

    // myelin ipc call wallpaper set ~/Pictures/Wallpapers/a.jpg
    // With wallpaper.perScreen, set, next, previous, random and get act on
    // the island's monitor (setOutput names one); otherwise on every monitor.
    // set and setOutput answer "ok" or what is wrong with the path; a file
    // that turns out not to load gets a warning in the log and changes nothing.
    IpcHandler {
        target: "wallpaper"

        function set(path: string): string {
            return Wallpapers.set(path, IslandState.output);
        }
        function setOutput(path: string, output: string): string {
            if (!Settings.wallpaper.perScreen)
                return "wallpaper.perScreen is off: use set";
            if (!Focus.hasOutput(output))
                return `no output named ${output}`;
            return Wallpapers.set(path, output);
        }
        function next(): void {
            Wallpapers.step(1, IslandState.output);
        }
        function previous(): void {
            Wallpapers.step(-1, IslandState.output);
        }
        function random(): void {
            Wallpapers.random(IslandState.output);
        }
        function get(): string {
            return Wallpapers.pathFor(IslandState.output);
        }
    }
}
