pragma Singleton

import QtQuick
import Quickshell

import qs.services

import "Players.js" as Players

// Gallery fixture for modules/media/Media.qml: the world's players (Fixture,
// in qs.services) as plain objects shaped like MprisPlayer, media.ignore
// applied; the current one by their stamps (Players.current). The buttons
// do nothing.
//
// world.media: { players: [{ identity, desktopEntry, dbusName, title,
// artist, album, art, playing, playbackState ("paused" or "stopped" while
// not playing), length (0: none), position, canTogglePlaying, canSeek,
// canGoNext, canGoPrevious, canRaise (each true when left out), stamp
// (when it was last used or started; 0 or left out: never) }] }
Singleton {
    id: root

    readonly property var data: Fixture.world.media ?? {}

    readonly property var players: Players.shown((data.players ?? []).map(p => ({
                    identity: p.identity ?? "",
                    desktopEntry: p.desktopEntry ?? "",
                    dbusName: p.dbusName ?? "",
                    trackTitle: p.title ?? "",
                    trackArtist: p.artist ?? "",
                    trackAlbum: p.album ?? "",
                    trackArtUrl: p.art ? "file://" + p.art : "",
                    isPlaying: p.playing ?? false,
                    playbackState: p.playbackState ?? "paused",
                    length: p.length ?? 0,
                    position: p.position ?? 0,
                    positionSupported: true,
                    lengthSupported: true,
                    canTogglePlaying: p.canTogglePlaying ?? true,
                    canSeek: p.canSeek ?? true,
                    canGoNext: p.canGoNext ?? true,
                    canGoPrevious: p.canGoPrevious ?? true,
                    canRaise: p.canRaise ?? true,
                    stamp: p.stamp ?? 0
                })), Settings.valueAt("media.ignore"))
    readonly property var player: Players.current(players, p => p.stamp)
    readonly property var playingPlayer: Players.playing(players)
    readonly property bool available: player !== null
    // No windows: a player raises only itself (canRaise)
    readonly property var windows: []

    property bool watchPosition: false

    function stopped(p: var): bool {
        return p.playbackState === "stopped";
    }

    function togglePlaying(): void {
    }

    function previous(): void {
    }

    function next(): void {
    }

    function seek(seconds: real): void {
    }

    function seekBy(seconds: real): void {
    }

    function raise(): void {
    }

    function select(p: var): void {
    }

    function selectNext(): void {
    }
}
