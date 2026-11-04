import QtQuick

import qs.theme

// Base for the island's states. A view says how big the island should be
// (implicitWidth/implicitHeight) and fades in when it becomes the active one.
Item {
    id: root

    property bool active: false
    // Glued to the top edge (Rest notch) or floating below it
    property bool attached: false
    property real radius: implicitHeight / 2
    // Needs keyboard input while active (launcher, search, password fields)
    property bool wantsKeyboard: false

    opacity: active ? 1 : 0
    visible: opacity > 0
    enabled: active

    Behavior on opacity {
        NumberAnimation {
            duration: root.active ? Theme.fadeInDuration : Theme.fadeOutDuration
            easing.type: Easing.OutCubic
        }
    }
}
