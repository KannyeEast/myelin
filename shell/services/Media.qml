pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Mpris

// The current media player, over MPRIS: the one playing, else the one that
// played last, else the first one there is.
Singleton {
    id: root

    // qmllint disable missing-property
    readonly property var players: Mpris.players.values
    // qmllint enable missing-property
    readonly property MprisPlayer playingPlayer: players.find(p => p.isPlaying) ?? null
    // Kept when playback pauses, so the island keeps showing that player
    property MprisPlayer lastPlayer: null
    readonly property MprisPlayer player: playingPlayer ?? (players.includes(lastPlayer) ? lastPlayer : players[0] ?? null)

    readonly property bool available: player !== null
    readonly property string title: player ? player.trackTitle : ""
    readonly property string artist: player ? player.trackArtist : ""
    // Cover image URL (file:// or http(s)://), "" when the player sends none
    readonly property string artUrl: player ? player.trackArtUrl : ""
    readonly property bool playing: player ? player.isPlaying : false
    // 0..1 through the track; 0 when the player doesn't report it
    readonly property real position: player && player.positionSupported && player.lengthSupported && player.length > 0 ? Math.min(1, player.position / player.length) : 0

    // The current player moved on to another track with a title. Not sent when
    // the current player itself changes (another one starts playing).
    signal trackStarted(title: string, artist: string)

    onPlayingPlayerChanged: if (playingPlayer)
        lastPlayer = playingPlayer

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

    // MPRIS doesn't send position updates while playing; ask once a second
    Timer {
        running: root.playing
        repeat: true
        interval: 1000
        onTriggered: root.player.positionChanged()
    }
}
