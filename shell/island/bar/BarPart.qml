import QtQuick

// Base of a part of the bar (registry/BarParts.qml names them): what a
// zone's slot loads. A part is as big as what it draws (its implicit size).
Item {
    // It has something to show; one that doesn't takes no room (a battery
    // part without a battery, dots without workspaces, an empty tray
    // without the mic glyph)
    property bool shown: true
    // The room the part that folds has in its zone (the zone sets it on that
    // part only); -1: it doesn't fold here
    property real room: -1
    // How many items it draws, set by the part that folds (BarView hands it
    // to IslandState.barFoldCount)
    property int count: 0
}
