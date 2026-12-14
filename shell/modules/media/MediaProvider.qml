import QtQuick

import qs.services

// Gives Bus whether a media player plays (idle.inhibitWhenPlaying), while it
// exists (one in Main.qml: while the media module is on).
MediaSource {
    id: root

    playing: Media.playingPlayer !== null

    Component.onCompleted: Bus.media = root
}
