import QtQuick

import qs.theme
import qs.widgets

// A value that opens a choice or names a mode (an output device, Linked): a
// pill with an optional icon, the value as `text`, an optional dimmer
// `detail` after it (a Bluetooth output's battery) and, with `opens`, a
// chevron (a click opens a list). `dot`: a small dot before it in
// Theme.good (what it names is busy in the background: a media player
// playing that isn't the current one). `active`: lit in the accent while
// the thing it names is on (or its list is open); the view sets it. A click,
// Enter or Space emits `clicked` (a held key once). Keyboard focus (a view
// gives it) shows the focus ring until the pointer clicks it. Disabled:
// dimmed, no hover. The tap grabs the press (WithinBounds), so a row under
// the chip doesn't see the click as its own.
Rectangle {
    id: root

    property string text
    property string detail: ""
    // An Icons path; "" for none
    property string icon: ""
    property bool opens: false
    property bool dot: false
    property bool active: false

    signal clicked

    implicitHeight: Theme.chipHeight
    implicitWidth: content.implicitWidth + 2 * Theme.chipPadding
    radius: height / 2
    color: active ? Theme.accentSoft : Theme.fill
    opacity: enabled ? 1 : Theme.disabledOpacity

    Accessible.role: Accessible.Button
    Accessible.name: text
    Accessible.checked: active

    Keys.onPressed: event => {
        if (event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter && event.key !== Qt.Key_Space)
            return;
        // A held key clicks once, not at the repeat rate
        event.accepted = true;
        if (event.isAutoRepeat)
            return;
        ring.keyUsed();
        clicked();
    }

    HoverFill {
        radius: root.radius
        color: tap.pressed ? Theme.pressShade : Theme.lift
        shown: hover.hovered || tap.pressed
    }

    FocusRing {
        id: ring

        cornerRadius: root.radius
    }

    HoverHandler {
        id: hover
    }

    TapHandler {
        id: tap

        gesturePolicy: TapHandler.WithinBounds
        onTapped: {
            ring.pointerUsed();
            root.clicked();
        }
    }

    Row {
        id: content

        anchors.centerIn: parent
        spacing: Theme.chipGap

        StatusDot {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.dot
            implicitWidth: Theme.statusDotSmall
            implicitHeight: Theme.statusDotSmall
            color: Theme.good
        }

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.icon !== ""
            width: Theme.iconSmall
            height: Theme.iconSmall
            path: root.icon !== "" ? root.icon : Icons.x
            color: label.color
        }

        Label {
            id: label

            anchors.verticalCenter: parent.verticalCenter
            text: root.text
            elide: Text.ElideNone
            color: root.active ? Theme.accentInk : Theme.inkDim
            font.pixelSize: Theme.smallFontSize
        }

        Label {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.detail !== ""
            text: root.detail
            elide: Text.ElideNone
            color: root.active ? Theme.accentInk : Theme.inkMuted
            tabular: true
            font.pixelSize: Theme.smallFontSize
        }

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.opens
            width: Theme.iconSmall
            height: Theme.iconSmall
            path: Icons.chevronDown
            color: label.color
        }
    }
}
