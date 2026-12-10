pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import Quickshell.Wayland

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
    // the current player itself changes (another one starts playing), nor for
    // the track it last sent: browsers send the same track again on a tab
    // switch or a reload.
    signal trackStarted(title: string, artist: string)
    property string lastTrack: ""

    // The player's own window has the focus: the user is looking at it. Either
    // the window's title shows the track (browsers name the tab after the
    // video, players after the track), or the window's app id and the
    // player's desktop entry or identity share a word ("zen-beta" and "zen",
    // "org.mozilla.firefox" and "Firefox"); words every app could carry don't
    // count.
    readonly property var genericWords: ["org", "com", "io", "net", "github", "app", "desktop", "browser", "player", "media", "beta", "nightly", "stable", "dev", "bin", "git", "flatpak"]

    function words(text: string): var {
        return text.toLowerCase().split(/[^a-z0-9]+/).filter(w => w.length > 1 && !genericWords.includes(w));
    }

    readonly property bool sourceFocused: {
        const w = ToplevelManager.activeToplevel;
        if (!player || !w)
            return false;
        const title = player.trackTitle;
        if (title !== "" && w.title.includes(title))
            return true;
        const app = words(w.appId);
        const own = [...words(player.desktopEntry), ...words(player.identity)];
        return app.some(x => own.includes(x));
    }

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
            const title = root.player.trackTitle;
            const artist = root.player.trackArtist;
            const track = title + "\n" + artist;
            if (title === "" || track === root.lastTrack)
                return;
            root.lastTrack = track;
            root.trackStarted(title, artist);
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
