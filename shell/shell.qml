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

    // myelin ipc call island toggle
    IpcHandler {
        target: "island"

        function toggle(): void {
            IslandState.toggle();
        }
        function open(mode: string): void {
            IslandState.open(mode, false);
        }
        function close(): void {
            IslandState.close();
        }
        function next(): void {
            IslandState.step(1);
        }
        function prev(): void {
            IslandState.step(-1);
        }
        function mode(): string {
            return IslandState.mode;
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
