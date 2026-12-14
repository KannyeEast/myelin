//@ pragma UseQApplication

// Bound: the side catchers reach root.focusReturn
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

import qs.generated
import qs.island
import qs.lock
import qs.registry
import qs.services
import qs.wallpaper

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

    // The wallpaper on every monitor (none with wallpaper.enable off, for
    // another wallpaper tool)
    Variants {
        model: Settings.wallpaper.enable ? Quickshell.screens : []

        WallpaperWindow {
            required property var modelData
            screen: modelData
        }
    }

    // The idle dim (idle.dim) on every monitor, from the dim stage until the
    // next input
    Variants {
        model: Idle.dimmed ? Quickshell.screens : []

        DimWindow {
            required property var modelData
            screen: modelData
        }
    }

    // A click on another monitor closes a pinned state too (the main
    // monitor's catcher is in Island). niri has already focused the clicked
    // monitor by then, so the focus stays there: no way back.
    Variants {
        model: root.sideScreens

        ClickCatcher {
            required property var modelData
            screen: modelData
            onClosing: root.focusReturn = ""
        }
    }

    // The output focusIsland took the keyboard focus from; "" when it took none
    property string focusReturn: ""

    // niri gives a layer surface exclusive keyboard focus only on the focused
    // output, so a keybind pressed on another monitor moves the focus to the
    // island's monitor; otherwise Escape and typing would go nowhere. That
    // output is remembered for the way back (returnFocus).
    function focusIsland(): void {
        const name = mainScreen ? mainScreen.name : "";
        if (IslandState.pinned && name !== "" && Compositor.focusedOutput !== "" && Compositor.focusedOutput !== name) {
            focusReturn = Compositor.focusedOutput;
            Compositor.focusOutput(name);
        }
    }

    // Pinned again (a keybind, dock or peek click, a pairing request) while
    // the focus was on its way back: the island takes the keyboard back, and
    // the way back is remembered for its next close. Without this the focus
    // would arrive on the other monitor and leave the open island without
    // the keyboard.
    function keepFocus(): void {
        const back = Compositor.restoreTarget;
        if (back === "")
            return;
        const sent = Compositor.cancelRestore();
        focusReturn = back;
        const name = mainScreen ? mainScreen.name : "";
        if (sent && name !== "")
            Compositor.focusOutput(name);
    }

    // The pinned island closed (Escape, a pick, a launch, auto-close, a click
    // outside): with island.restoreFocus the focus goes back to the output
    // focusIsland took it from, and the compositor focuses that output's
    // active window, the one that had the focus. Without it the focus would
    // stay on the window under the island (and a paste would land there).
    // Not after a click on another monitor (its catcher clears focusReturn),
    // when a bind moved the focus off the island's monitor meanwhile, or when
    // that output is gone.
    function returnFocus(): void {
        const back = focusReturn;
        focusReturn = "";
        const name = mainScreen ? mainScreen.name : "";
        if (back !== "" && Settings.islandRestoreFocus && Compositor.focusedOutput === name && hasOutput(back))
            Compositor.restoreFocus(back);
    }

    // myelin ipc call island toggle
    // Opened here, a state is pinned (see IslandState).
    IpcHandler {
        target: "island"

        function toggle(): void {
            IslandState.toggle();
            root.focusIsland();
        }
        // Any mode but peek (a peek only comes from events) and states that
        // are off (IslandState.enabled); rest closes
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

    // Tells IslandState which output it is on, for the fullscreen check
    Binding {
        target: IslandState
        property: "output"
        value: root.mainScreen ? root.mainScreen.name : ""
    }

    // Events peek through Peeks (the rules: island/Peeks.qml): only over the
    // rest notch or a peek, so never while the sound state is open.
    Connections {
        target: Audio

        function onAdjusted(volume: real, muted: bool): void {
            Peeks.level("volume", {
                level: volume,
                muted: muted
            });
        }
        function onSwitched(name: string, headphones: bool): void {
            Peeks.status("output", {
                name: name,
                headphones: headphones
            });
        }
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

    // A brightness or keyboard light key peeks with the level it asked for.
    // Changes made elsewhere (another tool, a firmware hotkey) move the
    // sliders but don't peek.
    function peekBrightness(kind: string, device: var): void {
        if (device !== null)
            Peeks.level(kind, {
                level: Brightness.levelOf(device, device.target)
            });
    }

    // myelin ipc call brightness up
    // For the brightness keys: up, down and set <percent> change the
    // displays brightness.keys names (all, or the one on the focused output);
    // kbdUp and kbdDown the keyboard light. get lists the levels.
    IpcHandler {
        target: "brightness"

        function up(): void {
            root.peekBrightness("brightness", Brightness.step(1, Compositor.focusedOutput));
        }
        function down(): void {
            root.peekBrightness("brightness", Brightness.step(-1, Compositor.focusedOutput));
        }
        function set(percent: int): void {
            root.peekBrightness("brightness", Brightness.setPercent(percent, Compositor.focusedOutput));
        }
        function kbdUp(): void {
            root.peekBrightness("keyboard", Brightness.stepKeyboard(1));
        }
        function kbdDown(): void {
            root.peekBrightness("keyboard", Brightness.stepKeyboard(-1));
        }
        function get(): string {
            return Brightness.describe();
        }
    }

    // The pairing request and notifications peek whenever Peeks lets one:
    // the queue changed, the island is back at rest, a fullscreen window
    // went away
    function peekNext(): void {
        Peeks.pick();
    }

    // While the bar or a panel is open (peek.whileOpen "history") or
    // peek.notifications is off, non-critical ones go to the history
    Binding {
        target: Notifications
        property: "routeToHistory"
        value: Peeks.routeToHistory
    }

    // Also keeps the Notifications singleton (the server) loaded from the start
    Connections {
        target: Notifications

        // Any change: a critical one may arrive behind waiting ones
        function onQueueChanged(): void {
            Qt.callLater(root.peekNext);
        }
        // Dismissed, withdrawn by its app or replaced by a stack tag
        function onWithdrawn(entry: NotificationEntry): void {
            if (IslandState.mode === "peek" && IslandState.peekKind === "notification" && IslandState.peekData.entry === entry)
                IslandState.closeWith("dismissed");
        }
        function onRepeated(entry: NotificationEntry): void {
            if (IslandState.mode === "peek" && IslandState.peekData.entry === entry)
                IslandState.restartPeek();
        }
    }

    // An app or a command started from the launcher ended with an error
    // within its first seconds: a low notification says so ("Blender ·
    // couldn't start", "htop -d 5 · exited 1"); for a command typed with a
    // leading space ("Command · exited 1") only a peek, kept nowhere
    Connections {
        target: Launch

        function onFailed(name: string, icon: string, code: int, kind: string, keep: bool): void {
            Notifications.post({
                appName: name,
                icon: icon,
                summary: kind === "app" ? "couldn't start" : `exited ${code}`,
                urgency: NotificationUrgency.Low,
                transient: !keep
            });
        }
    }

    Connections {
        target: IslandState

        function onPinnedChanged(): void {
            if (!IslandState.pinned)
                root.returnFocus();
            else
                root.keepFocus();
        }
        // The pointer left the peek: a pairing request held back meanwhile
        // may take its place now
        function onPeekHeldChanged(): void {
            if (!IslandState.peekHeld)
                Qt.callLater(root.peekNext);
        }
        function onModeChanged(): void {
            if (IslandState.mode === "rest")
                Qt.callLater(root.peekNext);
            else if (IslandState.mode === "notifications")
                Notifications.markSeen();
        }
        // The fullscreen window went away: what waited not too long peeks now
        function onFullscreenWindowChanged(): void {
            if (!IslandState.fullscreenWindow)
                Peeks.leftFullscreen();
            Qt.callLater(root.peekNext);
        }
        // A notification peek pushed away by another peek or an opened state
        // comes back later with the time it had left (Notifications.peekDone);
        // the summary's notifications leave the queue or keep waiting
        // (Peeks.summaryDone); the pairing peek may come back (Peeks.pairingEnded)
        function onPeekEnded(kind: string, data: var, reason: string, remaining: int): void {
            if (kind === "notification")
                Notifications.peekDone(data.entry ?? null, reason, remaining);
            else if (kind === "summary")
                Peeks.summaryDone(reason, remaining);
            else if (kind === "pairing")
                Peeks.pairingEnded(reason);
        }
    }

    // A pairing request (often from the device's side) shows up where it can
    // be answered: with the island closed a pairing peek with its answers,
    // else (and for a code to type) the network view on its Bluetooth part
    // (Peeks.request)
    Connections {
        target: Bluez

        function onRequestKindChanged(): void {
            Peeks.request();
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

    // myelin ipc call tray list
    // One line per tray item, "id<TAB>title" (hidden ones too), the names
    // tray.hide takes.
    IpcHandler {
        target: "tray"

        function list(): string {
            return Tray.list();
        }
    }

    // myelin ipc call notifications dismissLatest
    // "Latest": the one on the peek, else the newest in the history.
    IpcHandler {
        target: "notifications"

        function dismissLatest(): void {
            Notifications.dismiss(Notifications.latest());
        }
        // Its default action, else its first
        function invokeLatest(): void {
            const e = Notifications.latest();
            if (Notifications.invoke(e, "") && IslandState.mode === "peek" && IslandState.peekData.entry === e)
                IslandState.closeWith("clicked");
        }
        function clear(): void {
            Notifications.clear();
        }
        function open(): void {
            IslandState.open("notifications", false);
            root.focusIsland();
        }
        // Do not disturb: toggle (on until turned off), on for `minutes`
        // (0 = until turned off), off, and the state as text
        function dnd(): void {
            Notifications.setDnd(!Notifications.dnd, 0);
        }
        function dndOn(minutes: int): void {
            Notifications.setDnd(true, Math.max(0, minutes));
        }
        function dndOff(): void {
            Notifications.setDnd(false, 0);
        }
        function dndStatus(): string {
            if (!Notifications.dnd)
                return "off";
            return Notifications.dndUntil > 0 ? "on until " + Qt.formatDateTime(new Date(Notifications.dndUntil), "yyyy-MM-dd HH:mm") : "on";
        }
    }

    // A connected monitor has this output name
    function hasOutput(name: string): bool {
        for (const s of Quickshell.screens) {
            if (s.name === name)
                return true;
        }
        return false;
    }

    // myelin ipc call wallpaper set ~/Pictures/Wallpapers/a.jpg
    // With wallpaper.perOutput, set, next, previous, random and get act on
    // the island's monitor (setOutput names one); otherwise on every monitor.
    // set and setOutput answer "ok" or what is wrong with the path; a file
    // that turns out not to load gets a warning in the log and changes nothing.
    IpcHandler {
        target: "wallpaper"

        function set(path: string): string {
            return Wallpapers.set(path, IslandState.output);
        }
        function setOutput(path: string, output: string): string {
            if (!Settings.wallpaper.perOutput)
                return "wallpaper.perOutput is off: use set";
            if (!root.hasOutput(output))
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
    // suspend) until allowSleep or a restart; toggle switches.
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
    // (generated/Mains.qml). The last child: new children go after the
    // others, which a hot reload matches by position (LockScreen stays first).
    Mains {}
}
