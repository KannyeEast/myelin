import QtQuick

// The media players' provider for Bus (Bus.media): an instance binds
// `playing` and registers itself (Component.onCompleted: Bus.media = <it>).
QtObject {
    // A player plays
    property bool playing: false
}
