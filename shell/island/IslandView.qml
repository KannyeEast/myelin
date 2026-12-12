import QtQuick

import qs.theme

// Base for the island's states. A view says how big the island should be
// (implicitWidth/implicitHeight) and fades in when it becomes the active one.
Item {
    id: root

    property bool active: false
    // Hanging from the top edge (rest notch, peeks) or floating below it
    property bool attached: false
    property real radius: implicitHeight / 2
    // Needs keyboard input while active (launcher, search, password fields)
    property bool wantsKeyboard: false

    opacity: 0
    visible: opacity > 0
    enabled: active

    Component.onCompleted: opacity = active ? 1 : 0

    // The view going away fades first; the one coming in waits for it, so the
    // two never show on top of each other while the shape morphs. Explicit
    // animations, not a Behavior: a Behavior reads durations bound to `active`
    // before they update, so each side got the other's timing.
    onActiveChanged: {
        if (active) {
            fadeOut.stop();
            fadeIn.restart();
        } else {
            fadeIn.stop();
            fadeOut.restart();
        }
    }

    SequentialAnimation {
        id: fadeIn

        PauseAnimation {
            duration: Theme.fadeOutDuration
        }
        NumberAnimation {
            target: root
            property: "opacity"
            to: 1
            duration: Theme.fadeInDuration
            easing.type: Easing.OutCubic
        }
    }

    NumberAnimation {
        id: fadeOut

        target: root
        property: "opacity"
        to: 0
        duration: Theme.fadeOutDuration
        easing.type: Easing.OutCubic
    }
}
