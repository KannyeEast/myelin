pragma Singleton

import QtQuick
import Quickshell

// Mock: sample data, touches nothing on the system. A real backend replaces this
// file and keeps the interface.
Singleton {
    id: root

    readonly property string title: "Evergreen"
    readonly property string artist: "Talvihorros"
    property bool playing: true
    property real position: 0.38

    function togglePlaying(): void {
        playing = !playing;
    }

    function previous(): void {
        position = 0;
    }

    function next(): void {
        position = 0;
    }

    Timer {
        running: root.playing
        repeat: true
        interval: 1000
        onTriggered: root.position = (root.position + 0.005) % 1
    }
}
