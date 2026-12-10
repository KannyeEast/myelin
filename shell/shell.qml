//@ pragma UseQApplication

import QtQuick
import Quickshell
import Quickshell.Io

import qs.island
import qs.services

ShellRoot {
    id: root

    // Settings.mainOutput by output name or model, else the largest monitor
    readonly property ShellScreen mainScreen: {
        const screens = Quickshell.screens;
        const wanted = Settings.mainOutput;
        let best = null;
        for (const s of screens) {
            if (wanted !== "" && (s.name === wanted || s.model.includes(wanted)))
                return s;
            if (!best || s.width * s.height > best.width * best.height)
                best = s;
        }
        return best;
    }

    readonly property var sideScreens: {
        const others = [];
        for (const s of Quickshell.screens) {
            if (s !== mainScreen)
                others.push(s);
        }
        return others;
    }

    // A window whose output goes away is closed by the compositor and never
    // reopens, even if `screen` is rebound. Variants builds a fresh island for
    // every new main screen object instead (a re-plugged output is a new one).
    Variants {
        model: root.mainScreen ? [root.mainScreen] : []

        Island {
            required property var modelData
            screen: modelData
        }
    }

    Variants {
        model: root.sideScreens

        SideStrip {
            required property var modelData
            screen: modelData
        }
    }

    // A click on another monitor closes a pinned state too (the main
    // monitor's catcher is in Island)
    Variants {
        model: root.sideScreens

        ClickCatcher {
            required property var modelData
            screen: modelData
        }
    }

    // niri gives a layer surface exclusive keyboard focus only on the focused
    // output, so a keybind pressed on another monitor moves the focus to the
    // island's monitor; otherwise Escape and typing would go nowhere
    function focusIsland(): void {
        const name = mainScreen ? mainScreen.name : "";
        if (IslandState.pinned && name !== "" && Compositor.focusedOutput !== "" && Compositor.focusedOutput !== name)
            Compositor.focusOutput(name);
    }

    // myelin ipc call island toggle
    // Opened here, a state is pinned (see IslandState).
    IpcHandler {
        target: "island"

        function toggle(): void {
            IslandState.toggle();
            root.focusIsland();
        }
        // Any mode but peek (a peek only comes from events); rest closes
        function open(mode: string): void {
            IslandState.open(mode, false);
            root.focusIsland();
        }
        function close(): void {
            IslandState.close();
        }
        function mode(): string {
            return IslandState.mode;
        }
    }

    // Events peek: only over the rest notch (IslandState.peek), so never while
    // the sound or media state is open
    Connections {
        target: Audio

        function onAdjusted(volume: real, muted: bool): void {
            IslandState.peek("volume", {
                level: volume,
                muted: muted
            });
        }
    }

    Connections {
        target: Media

        function onTrackStarted(title: string, artist: string): void {
            IslandState.peek("media", {
                title: title,
                artist: artist
            });
        }
    }

    Connections {
        target: Notifications

        function onPosted(summary: string): void {
            IslandState.peek("notification", {
                summary: summary
            });
        }
    }

    // A pairing request (often from the device's side) shows up where it can
    // be answered: the network view opens on its Bluetooth part
    Connections {
        target: Bluez

        function onRequestKindChanged(): void {
            if (Bluez.requestKind !== "")
                IslandState.open("network", false);
        }
    }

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

    // myelin ipc call bluetooth accept
    // Answers the open pairing request, like the network view does.
    IpcHandler {
        target: "bluetooth"

        function accept(): void {
            Bluez.accept();
        }
        function reject(): void {
            Bluez.reject();
        }
        function submit(code: string): void {
            Bluez.submit(code);
        }
    }
}
