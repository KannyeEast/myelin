import QtQuick
import QtQuick.Layouts

import qs.theme
import qs.widgets

// An action as an icon over its label, without a frame (Power's actions):
// the hover fill shows it can be clicked, a click emits `clicked`. Grabs the
// press (WithinBounds) like the other controls. Tiles in a row share its
// width evenly, whatever their labels.
Rectangle {
    id: root

    property string text
    // An Icons path
    required property string icon

    signal clicked

    Layout.fillWidth: true
    Layout.preferredWidth: 1
    implicitWidth: Math.max(label.implicitWidth, Theme.iconButtonSize) + 2 * Theme.rowPadding
    implicitHeight: column.implicitHeight + 2 * Theme.rowPadding
    radius: Theme.rowRadius
    color: "transparent"
    opacity: enabled ? 1 : Theme.disabledOpacity

    Accessible.role: Accessible.Button
    Accessible.name: text

    HoverFill {
        radius: root.radius
        color: tap.pressed ? Theme.selection : Theme.hover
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

    ColumnLayout {
        id: column

        anchors.centerIn: parent
        spacing: Theme.gap

        Icon {
            Layout.alignment: Qt.AlignHCenter
            path: root.icon
            color: hover.hovered ? Theme.ink : Theme.inkDim
        }

        Label {
            id: label

            Layout.alignment: Qt.AlignHCenter
            text: root.text
            elide: Text.ElideNone
            font.pixelSize: Theme.smallFontSize
        }
    }
}
