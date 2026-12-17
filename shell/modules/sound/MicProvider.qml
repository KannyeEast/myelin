import QtQuick

import qs.services

// Gives Bus the microphone in use (the bar's mic glyph), while it exists
// (one in Main.qml: while the sound module is on). `shown` follows
// Audio.micShown, so sound.mic false hides the glyph too.
MicSource {
    id: root

    shown: Audio.micShown
    apps: Audio.recordingApps

    Component.onCompleted: Bus.mic = root
}
