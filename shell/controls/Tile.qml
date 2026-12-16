import QtQuick
import QtQuick.Layouts

import qs.theme
import qs.widgets

// An action as an icon over its label, without a frame (Power's actions):
// the hover fill shows it can be clicked, a click emits `clicked`. Grabs the
// press (WithinBounds) like the other controls. Tiles in a row share its
// width evenly, whatever their labels. `lit` (a toggle that is on): the
// accent's fill under an accent glyph and label; the pointer on it shows the
// selection fill in its place.
Rectangle {
    id: root

    property string text
    // An Icons path
    required property string icon
    // A toggle (lit while on)
    property bool checkable: false
    property bool lit: false
    // The pointer is on it (a view's caption)
    readonly property alias hovered: hover.hovered

    signal clicked

    Layout.fillWidth: true
    Layout.preferredWidth: 1
    implicitWidth: Math.max(label.implicitWidth, Theme.tileIconSize) + 2 * Theme.rowPadding
    implicitHeight: Theme.tileHeight
    radius: Theme.rowRadius
    color: "transparent"
    opacity: enabled ? 1 : Theme.disabledOpacity

    Accessible.role: Accessible.Button
    Accessible.name: text
    Accessible.checkable: root.checkable
    Accessible.checked: lit

    HoverFill {
        radius: root.radius
        color: Theme.accentLit
        shown: root.lit && !hover.hovered && !tap.pressed
    }

    HoverFill {
        radius: root.radius
        color: tap.pressed || root.lit ? Theme.selection : Theme.hover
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
            implicitWidth: Theme.tileIconSize
            implicitHeight: Theme.tileIconSize
            path: root.icon
            color: root.lit ? Theme.accentInk : hover.hovered ? Theme.ink : Theme.inkDim
        }

        Label {
            id: label

            Layout.alignment: Qt.AlignHCenter
            text: root.text
            elide: Text.ElideNone
            color: root.lit ? Theme.accentInk : hover.hovered ? Theme.ink : Theme.inkDim
            font.pixelSize: Theme.smallFontSize
        }
    }
}
