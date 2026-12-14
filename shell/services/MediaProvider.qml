import QtQuick

// Gives Bus whether a media player plays (idle.inhibitWhenPlaying), while it
// exists.
MediaSource {
    id: root

    playing: Media.playingPlayer !== null

    Component.onCompleted: Bus.media = root
}
