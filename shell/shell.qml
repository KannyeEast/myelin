//@ pragma UseQApplication

// Bound: the Variants delegates take modelData as a required property and
// reach outer ids only qualified (root.x)
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

import qs.generated
import qs.island
import qs.lock
import qs.registry
import qs.services

ShellRoot {
    id: root

    // The session lock. The first child, and it stays first: a hot reload
    // matches the old and new children by position, and the lock is only
    // kept when LockScreen meets its old self (see LockScreen).
    LockScreen {
        mainOutput: root.mainScreen ? root.mainScreen.name : ""
    }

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

    // Starts the look-up of the tools the features run, once: a warning per
    // missing one (services/Tools.qml)
    readonly property bool toolsChecked: Tools.checked

    // Creates Battery at start, so its low-battery notice runs without the
    // bar's battery part or the power panel (services/Battery.qml)
    readonly property bool batteryLow: Battery.batteryLow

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
            output: modelData.name
        }
    }

    // The idle dim (idle.dim) on every monitor, from the dim stage until the
    // next input has lifted it; the island stays bright while the countdown
    // peeks. In the place of the Variants it replaced: a hot reload matches
    // children by position.
    IdleDim {
        mainOutput: root.mainScreen ? root.mainScreen.name : ""
        hole: countdown.hole
    }

    // A click on another monitor closes a pinned state too (the main
    // monitor's catcher is in Island). niri has already focused the clicked
    // monitor by then, so the focus stays there: no way back.
    Variants {
        model: root.sideScreens

        ClickCatcher {
            required property var modelData
            screen: modelData
            onClosing: Focus.focusReturn = ""
        }
    }

    // myelin ipc call island toggle
    // Opened here, a state is pinned (see IslandState).
    IpcHandler {
        target: "island"

        function toggle(): void {
            Focus.toggle();
        }
        // Any mode but peek (a peek only comes from events) and states that
        // are off (IslandState.enabled); rest closes
        function open(mode: string): void {
            Focus.open(mode);
        }
        function close(): void {
            IslandState.close();
        }
        function mode(): string {
            return IslandState.mode;
        }
        // One line per view (shell/registry/Views.qml), "id<TAB>title<TAB>
        // group<TAB>on|off": the names open takes, for keybinds
        function views(): string {
            return Views.all.map(v => [v.id, v.title, v.group, IslandState.enabled(v.id) ? "on" : "off"].join("\t")).join("\n");
        }
        // Ends the peek showing; a notification stays in the history (the
        // next waiting one may peek)
        function dismissPeek(): void {
            if (IslandState.mode === "peek")
                IslandState.closeWith("dismissed");
        }
    }

    // Tells IslandState which output it is on, for the fullscreen check and
    // Focus
    Binding {
        target: IslandState
        property: "output"
        value: root.mainScreen ? root.mainScreen.name : ""
    }

    // The keyboard layout switched (a key, not the compositor reconnecting):
    // a status peek, with more than one layout
    Connections {
        target: Compositor

        function onLayoutSwitched(): void {
            if (Compositor.layoutCount > 1)
                Peeks.status("layout", {
                    name: Compositor.layoutName
                });
        }
    }

    // myelin ipc call lock lock
    // Locks the session (as loginctl lock-session does). There is no unlock:
    // only the password (or loginctl unlock-session) unlocks.
    IpcHandler {
        target: "lock"

        function lock(): void {
            Lock.lock();
        }
        function isLocked(): bool {
            return Lock.active;
        }
    }

    // myelin ipc call idle keepAwake
    // keepAwake holds every idle stage off (lock, monitors off, dim,
    // suspend) until allowSleep or a restart; toggle switches. The power
    // panel's Awake is the same switch.
    IpcHandler {
        target: "idle"

        function keepAwake(): void {
            Idle.keepAwake = true;
        }
        function allowSleep(): void {
            Idle.keepAwake = false;
        }
        function toggle(): void {
            Idle.keepAwake = !Idle.keepAwake;
        }
    }

    // Each module's runtime Scope (its Main.qml), while the module is on
    // (generated/Mains.qml). New children go after it: a hot reload matches
    // children by position (LockScreen stays first).
    Mains {}

    // The island goes to rest when the lock comes up, so it is at rest
    // after the unlock
    Connections {
        target: Lock

        function onActiveChanged(): void {
            if (Lock.active)
                IslandState.close();
        }
    }

    // While the idle dim is up, the countdown to the lock as a peek
    IdleCountdown {
        id: countdown
    }
}
