pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import Quickshell.Wayland

import qs.services

import "Players.js" as Players

// The media players, over MPRIS, but those media.ignore names, and the
// current one: the player last used (an action from the media view or the
// `media` IPC target, a pick) or that last started playing; before any of
// that, the one playing, else the first (Players.current).
Singleton {
    id: root

    // qmllint disable missing-property
    readonly property var players: Players.shown(Mpris.players.values, Settings.valueAt("media.ignore"))
    // qmllint enable missing-property
    readonly property MprisPlayer player: Players.current(players, p => root.stamps[p.dbusName] ?? 0)
    // One that plays, for Bus (idle.inhibitWhenPlaying)
    readonly property MprisPlayer playingPlayer: Players.playing(players)
    readonly property bool available: player !== null
    // When each player (by bus name) was last used or started, as a count
    // that goes up: { dbusName: n }; a player that goes away is forgotten
    property var stamps: ({})
    property int stampCount: 0
    // Set while a view shows the position. MprisPlayer only says its
    // position changed when asked to (or on a jump), so the Timer below asks
    // once a second, and only while it is on screen.
    property bool watchPosition: false

    // `p` is used or started now: it becomes the current one
    function stamp(p: var): void {
        if (!p)
            return;
        stampCount++;
        const s = Object.assign({}, stamps);
        s[p.dbusName] = stampCount;
        stamps = s;
    }

    function forget(dbusName: string): void {
        const s = Object.assign({}, stamps);
        delete s[dbusName];
        stamps = s;
    }

    // Stopped, not paused (its row in the Players list)
    function stopped(p: var): bool {
        return p.playbackState === MprisPlaybackState.Stopped;
    }

    function togglePlaying(): void {
        if (Players.can(player).toggle) {
            stamp(player);
            player.togglePlaying();
        }
    }

    function previous(): void {
        if (Players.can(player).previous) {
            stamp(player);
            player.previous();
        }
    }

    function next(): void {
        if (Players.can(player).next) {
            stamp(player);
            player.next();
        }
    }

    // seconds: where to jump to in the current track
    function seek(seconds: real): void {
        if (Players.can(player).seek) {
            stamp(player);
            player.position = Math.max(0, Math.min(player.length, seconds));
        }
    }

    // Jumps `seconds` on (back, below 0) from where it is
    function seekBy(seconds: real): void {
        if (player)
            seek(player.position + seconds);
    }

    // The open windows (Wayland toplevels), to find a player's own
    // qmllint disable missing-property
    readonly property var windows: ToplevelManager.toplevels.values
    // qmllint enable missing-property

    // Brings the current player's window up: the player is asked, and its
    // window (Players.windowOf) is focused, as a compositor such as niri
    // lets no app focus itself (the ask only marks it urgent)
    function raise(): void {
        if (Players.can(player, windows).raise) {
            stamp(player);
            if (player.canRaise)
                player.raise();
            Players.windowOf(player, windows)?.activate();
        }
    }

    // Makes a shown player the current one (a pick is a use)
    function select(p: var): void {
        if (players.includes(p))
            stamp(p);
    }

    // Makes the next shown player the current one, round to the first
    function selectNext(): void {
        select(Players.step(players, player, 1));
    }

    // Every player, ignored ones too: one that starts playing (or is
    // playing when it appears) is stamped
    Instantiator {
        model: Mpris.players

        delegate: Connections {
            required property MprisPlayer modelData
            // Kept for onObjectRemoved: the player may be gone by then
            property string dbusName

            target: modelData
            Component.onCompleted: {
                dbusName = modelData.dbusName;
                if (modelData.isPlaying)
                    root.stamp(modelData);
            }

            function onIsPlayingChanged(): void {
                if (modelData.isPlaying)
                    root.stamp(modelData);
            }
        }

        // qmllint disable missing-property
        onObjectRemoved: (index, object) => root.forget(object.dbusName)
        // qmllint enable missing-property
    }

    // MPRIS doesn't send position updates while playing; ask once a second
    // while the position is on screen, and right away when it opens
    Timer {
        running: root.watchPosition && root.player !== null && root.player.isPlaying
        repeat: true
        interval: 1000
        triggeredOnStart: true
        onTriggered: root.player.positionChanged()
    }
}
