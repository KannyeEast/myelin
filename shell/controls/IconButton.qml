import QtQuick

import qs.theme
import qs.widgets

// A small round button with an icon, for repeated actions where a word
// would crowd (remove, mute, pin): a faint disc even at rest. `name` says
// what it does (Accessible.name; a view that wants a caption on hover gives
// it a CaptionSource reading `hovered`). `active`: lit in the accent (e.g.
// pinned). `square`: a rounded square, a little wider than high, in place
// of the disc (the notifications view's moon).
// `kind` "danger" tints the icon. `confirm`: the first tap only arms it, and
// while `armed` it is a Button in the disc's place (its confirm look: the
// icon and confirmText in danger red), which fires `clicked` on a second tap
// and disarms after Theme.confirmTimeout or when hidden; a view may set
// `armed` itself. The tap grabs the press (WithinBounds), so a row under it
// doesn't see the click as its own.
Rectangle {
    id: root

    // An Icons path
    required property string icon
    property string name: ""
    property string kind: "secondary"
    property bool active: false
    property bool square: false
    property bool confirm: false
    property string confirmText: ""
    // The armed state is the Button's: its timer and its hiding disarm it
    property alias armed: confirmButton.armed
    // The pointer is on it
    readonly property alias hovered: hover.hovered

    signal clicked

    implicitWidth: armed ? confirmButton.implicitWidth : square ? Theme.squareButtonWidth : Theme.iconButtonSize
    implicitHeight: Theme.iconButtonSize
    radius: square ? Theme.controlRadius : width / 2
    color: armed ? "transparent" : active ? Theme.accentSoft : kind === "danger" ? Theme.badSoft : Theme.fillSubtle
    opacity: enabled ? 1 : Theme.disabledOpacity

    Accessible.role: Accessible.Button
    Accessible.name: armed ? confirmText : name

    HoverFill {
        radius: root.radius
        color: tap.pressed ? Theme.pressShade : Theme.lift
        shown: (hover.hovered || tap.pressed) && !root.armed
    }

    HoverHandler {
        id: hover
    }

    TapHandler {
        id: tap

        enabled: !root.armed
        gesturePolicy: TapHandler.WithinBounds
        onTapped: {
            if (root.confirm)
                root.armed = true;
            else
                root.clicked();
        }
    }

    Icon {
        anchors.centerIn: parent
        visible: !root.armed
        width: Theme.iconSmall
        height: Theme.iconSmall
        path: root.icon
        color: root.active ? Theme.accentInk : root.kind === "danger" ? Theme.bad : hover.hovered ? Theme.ink : Theme.inkDim
    }

    Button {
        id: confirmButton

        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        visible: armed
        icon: root.icon
        confirm: true
        confirmText: root.confirmText
        onClicked: root.clicked()
    }
}
