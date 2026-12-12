import QtQuick

import qs.theme

// The hover fill of a control or row: covers its parent (give it the
// parent's radius) and fades in over Theme.hoverIn while `shown`, out over
// Theme.hoverOut. The animation is started by hand: a Behavior whose
// duration is bound to the direction reads the duration from before the
// change.
Rectangle {
    id: root

    property bool shown: false

    anchors.fill: parent
    opacity: 0

    onShownChanged: {
        fade.stop();
        fade.to = shown ? 1 : 0;
        fade.duration = shown ? Theme.hoverIn : Theme.hoverOut;
        fade.start();
    }
    Component.onCompleted: opacity = shown ? 1 : 0

    NumberAnimation {
        id: fade

        target: root
        property: "opacity"
    }
}
