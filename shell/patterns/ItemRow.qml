import QtQuick
import QtQuick.Layouts

import qs.controls
import qs.theme
import qs.widgets

// A row in a panel list (an app, a network, a device, an entry): `lead` (an
// icon or picture), `title`, `subtitle` (makes it a two-line row), `tag`
// (small items right after the title, e.g. a lock), `trailing` (values and
// marks on the right) and `actions` (buttons). The actions show only while
// the pointer is on the row or it is `selected`, and the trailing items give
// them their place meanwhile. Hover fill fades in and out; a selected row has
// the selection fill. A click emits `clicked`, a right or middle click
// `secondaryClicked` with its button; a click on a control in the row is the
// control's own (controls grab the press). `muted` dims the
// title (a result still pending); `mono` sets it in the mono font (a command,
// a calculation). Disabled: dimmed, no clicks.
//
// Named ItemRow, not Row: a view importing qs.patterns would get it in
// place of QtQuick's Row.
Rectangle {
    id: root

    property string title: ""
    property string subtitle: ""
    property bool selected: false
    property bool muted: false
    property bool mono: false
    property alias lead: leadBox.data
    property alias tag: tagRow.data
    property alias trailing: trailingRow.data
    property alias actions: actionsRow.data

    readonly property bool hovered: hover.hovered
    // Some action is there to show (RowLayout skips hidden items)
    readonly property bool hasActions: actionsRow.implicitWidth > 0
    readonly property bool showActions: hasActions && (hover.hovered || selected)

    signal clicked
    signal secondaryClicked(int button)

    Layout.fillWidth: true
    implicitWidth: line.implicitWidth + 2 * Theme.rowPadding
    implicitHeight: Math.max(subtitle !== "" ? Theme.rowHeightTall : Theme.rowHeight, leadBox.implicitHeight + 2 * Theme.rowPadding)
    radius: Theme.rowRadius
    color: selected ? Theme.selection : "transparent"
    opacity: enabled ? 1 : Theme.disabledOpacity

    Behavior on color {
        ColorAnimation {
            duration: Theme.quickDuration
        }
    }

    HoverFill {
        radius: root.radius
        color: Theme.hover
        shown: hover.hovered && !root.selected
    }

    HoverHandler {
        id: hover
    }

    TapHandler {
        onTapped: root.clicked()
    }

    TapHandler {
        acceptedButtons: Qt.RightButton | Qt.MiddleButton
        onTapped: (point, button) => root.secondaryClicked(button)
    }

    RowLayout {
        id: line

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: Theme.rowPadding
        anchors.rightMargin: Theme.rowPadding
        spacing: Theme.rowPadding

        Item {
            id: leadBox

            visible: implicitWidth > 0
            implicitWidth: childrenRect.width
            implicitHeight: childrenRect.height
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Theme.gapTight

            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.gap

                Label {
                    // As wide as the text, so the tag sits right after it;
                    // shrinks (elides) when the row is short of room. Whole
                    // pixels: the layout rounds a fractional width down and
                    // the text would elide.
                    Layout.fillWidth: true
                    Layout.maximumWidth: Math.ceil(implicitWidth)
                    visible: root.title !== ""
                    text: root.title
                    textFormat: Text.PlainText
                    mono: root.mono
                    color: root.muted ? Theme.inkMuted : Theme.ink
                }

                RowLayout {
                    id: tagRow

                    // Only as wide as its items (a nested layout fills by default)
                    Layout.fillWidth: false
                    spacing: Theme.gap
                }

                // Takes the room the title doesn't need: without an item
                // that can grow, a layout spreads the room around its items
                Item {
                    Layout.fillWidth: true
                }
            }

            Label {
                Layout.fillWidth: true
                visible: root.subtitle !== ""
                text: root.subtitle
                textFormat: Text.PlainText
                color: Theme.inkMuted
                font.pixelSize: Theme.smallFontSize
            }
        }

        RowLayout {
            id: trailingRow

            // Only as wide as its items (a nested layout fills by default)
            Layout.fillWidth: false
            visible: !root.showActions
            spacing: Theme.rowPadding
        }

        RowLayout {
            id: actionsRow

            // Only as wide as its items (a nested layout fills by default)
            Layout.fillWidth: false
            visible: root.showActions
            spacing: Theme.gap
        }
    }
}
