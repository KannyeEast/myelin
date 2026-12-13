import QtQuick

import qs.theme
import qs.widgets

// A button: a word, optionally after an icon, in a small frame. `kind`:
// "secondary" (fill and a hairline border; everything you click once),
// "primary" (accent fill; the one action a view exists for) or "danger".
// `confirm`: the first click only arms it (danger look and confirmText) for
// Theme.confirmTimeout, a second click while armed fires `clicked`; it also
// disarms when hidden, and a view may set `armed` itself. `busy`: busyText
// in place of the text, no clicks. The width fits the longest of the three
// texts, so a swap never moves the layout. Disabled: dimmed, no hover. Not
// keyboard-focusable yet.
//
// The tap grabs the press (WithinBounds), so a row under the button doesn't
// see the click as its own.
Rectangle {
    id: root

    property string text
    // An Icons path; "" for none
    property string icon: ""
    property string kind: "secondary"
    property bool busy: false
    property string busyText: ""
    property bool confirm: false
    property string confirmText: ""
    property bool armed: false

    readonly property string look: armed ? "danger" : kind
    readonly property string shownText: busy && busyText !== "" ? busyText : armed && confirmText !== "" ? confirmText : text
    readonly property int iconSize: Theme.buttonIconSize

    signal clicked

    implicitHeight: Theme.controlHeight
    implicitWidth: 2 * Theme.buttonPadding + (icon !== "" ? iconSize + Theme.buttonIconGap : 0) + Math.ceil(Math.max(textSize.advanceWidth, busySize.advanceWidth, confirmSize.advanceWidth))
    radius: Theme.controlRadius
    color: look === "primary" ? Theme.accent : look === "danger" ? Theme.badSoft : Theme.fill
    border.width: 1
    border.color: look === "primary" ? Theme.accent : look === "danger" ? Theme.badBorder : Theme.fillSubtle
    opacity: enabled || busy ? 1 : Theme.disabledOpacity

    Accessible.role: Accessible.Button
    Accessible.name: shownText

    onVisibleChanged: if (!visible)
        armed = false

    Timer {
        running: root.armed
        interval: Theme.confirmTimeout
        onTriggered: root.armed = false
    }

    TextMetrics {
        id: textSize

        font: label.font
        text: root.text
    }

    TextMetrics {
        id: busySize

        font: label.font
        text: root.busyText
    }

    TextMetrics {
        id: confirmSize

        font: label.font
        text: root.confirmText
    }

    HoverFill {
        radius: root.radius
        color: tap.pressed ? Theme.pressShade : Theme.lift
        shown: (hover.hovered || tap.pressed) && !root.busy
    }

    HoverHandler {
        id: hover
    }

    TapHandler {
        id: tap

        gesturePolicy: TapHandler.WithinBounds
        onTapped: {
            if (root.busy)
                return;
            if (root.confirm && !root.armed) {
                root.armed = true;
                return;
            }
            root.armed = false;
            root.clicked();
        }
    }

    Row {
        anchors.centerIn: parent
        spacing: Theme.buttonIconGap

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.icon !== ""
            width: root.iconSize
            height: root.iconSize
            path: root.icon !== "" ? root.icon : Icons.x
            color: label.color
        }

        Label {
            id: label

            anchors.verticalCenter: parent.verticalCenter
            text: root.shownText
            elide: Text.ElideNone
            color: root.look === "primary" ? Theme.inkOnAccent : root.look === "danger" ? Theme.bad : Theme.ink
            font.pixelSize: Theme.smallFontSize
        }
    }
}
