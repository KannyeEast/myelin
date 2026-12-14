pragma Singleton

import QtQuick
import Quickshell

import qs.services

// Gallery fixture for modules/media/Media.qml: the world's players (Fixture,
// in qs.services) as plain objects shaped like MprisPlayer; the buttons do
// nothing.
//
// world.media: { players: [{ identity, title, artist, art, playing, length,
// position, canSeek }], selected (index; else the playing one, else the
// first) }
Singleton {
    id: root

    readonly property var data: Fixture.world.media ?? {}

    readonly property var players: (data.players ?? []).map(p => ({
                identity: p.identity ?? "",
                trackTitle: p.title ?? "",
                trackArtist: p.artist ?? "",
                trackArtUrl: p.art ? "file://" + p.art : "",
                isPlaying: p.playing ?? false,
                length: p.length ?? 0,
                position: p.position ?? 0,
                canSeek: p.canSeek ?? true
            }))
    readonly property var playingPlayer: players.find(p => p.isPlaying) ?? null
    readonly property var player: data.selected !== undefined ? players[data.selected] ?? null : playingPlayer ?? players[0] ?? null

    readonly property bool available: player !== null
    readonly property string title: player ? player.trackTitle : ""
    readonly property string artist: player ? player.trackArtist : ""
    readonly property string artUrl: player ? player.trackArtUrl : ""
    readonly property bool playing: player ? player.isPlaying : false
    readonly property bool timed: player !== null && player.length > 0
    readonly property real length: timed ? player.length : 0
    readonly property real elapsed: timed ? Math.min(player.position, player.length) : 0
    readonly property real position: timed ? Math.min(1, player.position / player.length) : 0
    readonly property bool canSeek: timed && player.canSeek

    property bool watchPosition: false

    function togglePlaying(): void {
    }

    function previous(): void {
    }

    function next(): void {
    }

    function seek(seconds: real): void {
    }

    function select(p: var): void {
    }

    // Same as the real one
    function playerLabel(p: var): string {
        return p.trackTitle ? p.identity + " · " + p.trackTitle : p.identity;
    }
}
