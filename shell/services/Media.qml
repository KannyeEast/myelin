pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Mpris

// The current media player, over MPRIS: the one picked in the media view
// while it exists, else the one playing, else the one that played last, else
// the first one there is.
Singleton {
    id: root

    // qmllint disable missing-property
    readonly property var players: Mpris.players.values
    // qmllint enable missing-property
    readonly property MprisPlayer playingPlayer: players.find(p => p.isPlaying) ?? null
    // Kept when playback pauses, so the island keeps showing that player
    property MprisPlayer lastPlayer: null
    // Picked by hand (select); wins over the automatic choice until that
    // player goes away
    property MprisPlayer selected: null
    readonly property MprisPlayer automatic: playingPlayer ?? (players.includes(lastPlayer) ? lastPlayer : players[0] ?? null)
    readonly property MprisPlayer player: players.includes(selected) ? selected : automatic

    readonly property bool available: player !== null
    readonly property string title: player ? player.trackTitle : ""
    readonly property string artist: player ? player.trackArtist : ""
    // Cover image URL (file:// or http(s)://), "" when the player sends none
    readonly property string artUrl: player ? player.trackArtUrl : ""
    readonly property bool playing: player ? player.isPlaying : false
    // The player reports where it is in a track of known length
    readonly property bool timed: player !== null && player.positionSupported && player.lengthSupported && player.length > 0
    // Seconds; 0 unless timed
    readonly property real length: timed ? player.length : 0
    readonly property real elapsed: timed ? Math.min(player.position, player.length) : 0
    // 0..1 through the track; 0 when the player doesn't report it
    readonly property real position: timed ? Math.min(1, player.position / player.length) : 0
    // Seeking works: the player allows it and the target can be checked
    // against a known length
    readonly property bool canSeek: timed && player.canSeek
    // Set while a view shows the position. MprisPlayer only says its
    // position changed when asked to (or on a jump), so the Timer below asks
    // once a second, and only while it is on screen.
    property bool watchPosition: false

    // The current player moved on to another track with a title. Not sent when
    // the current player itself changes (another one starts playing).
    signal trackStarted(title: string, artist: string)

    onPlayingPlayerChanged: if (playingPlayer)
        lastPlayer = playingPlayer
    // A picked player that went away is forgotten: if it comes back, the
    // automatic choice stays until it is picked again
    onPlayersChanged: if (selected && !players.includes(selected))
        selected = null

    // postTrackChanged comes after the track's properties are updated, and
    // before the new playback status, so no check of `playing` here
    Connections {
        target: root.player

        function onPostTrackChanged(): void {
            if (root.player.trackTitle !== "")
                root.trackStarted(root.player.trackTitle, root.player.trackArtist);
        }
    }

    function togglePlaying(): void {
        if (player && player.canTogglePlaying)
            player.togglePlaying();
    }

    function previous(): void {
        if (player && player.canGoPrevious)
            player.previous();
    }

    function next(): void {
        if (player && player.canGoNext)
            player.next();
    }

    // seconds: where to jump to in the current track
    function seek(seconds: real): void {
        if (canSeek)
            player.position = Math.max(0, Math.min(length, seconds));
    }

    // Makes a player the current one (the media view's chooser); null goes
    // back to the automatic choice
    function select(p: var): void {
        selected = players.includes(p) ? p : null;
    }

    // "identity · title": two players of one app (two mpv windows) differ
    // by their track
    function playerLabel(p: var): string {
        return p.trackTitle ? p.identity + " · " + p.trackTitle : p.identity;
    }

    // MPRIS doesn't send position updates while playing; ask once a second
    // while the position is on screen, and right away when it opens
    Timer {
        running: root.watchPosition && root.playing
        repeat: true
        interval: 1000
        triggeredOnStart: true
        onTriggered: root.player.positionChanged()
    }
}
