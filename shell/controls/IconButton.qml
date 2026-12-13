import QtQuick

import qs.theme
import qs.widgets

// A small round button with an icon, for repeated actions where a word
// would crowd (remove, mute, pin): a faint disc even at rest. `name` says
// what it does (Accessible.name; the caption on hover comes with the
// island's caption slot). `active`: lit in the accent (e.g. pinned).
// `kind` "danger" tints the icon. The tap grabs the press (WithinBounds), so
// a row under it doesn't see the click as its own.
Rectangle {
    id: root

    // An Icons path
    required property string icon
    property string name: ""
    property string kind: "secondary"
    property bool active: false

    signal clicked

    implicitWidth: Theme.iconButtonSize
    implicitHeight: Theme.iconButtonSize
    radius: width / 2
    color: active ? Theme.accentSoft : kind === "danger" ? Theme.badSoft : Theme.fillSubtle
    opacity: enabled ? 1 : Theme.disabledOpacity

    Accessible.role: Accessible.Button
    Accessible.name: name

    HoverFill {
        radius: root.radius
        color: tap.pressed ? Theme.pressShade : Theme.lift
        shown: hover.hovered || tap.pressed
    }

    HoverHandler {
        id: hover
    }

    TapHandler {
        id: tap

        gesturePolicy: TapHandler.WithinBounds
        onTapped: root.clicked()
    }

    Icon {
        anchors.centerIn: parent
        width: Theme.iconSmall
        height: Theme.iconSmall
        path: root.icon
        color: root.active ? Theme.accentInk : root.kind === "danger" ? Theme.bad : hover.hovered ? Theme.ink : Theme.inkDim
    }
}
