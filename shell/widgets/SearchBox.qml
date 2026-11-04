import QtQuick
import QtQuick.Layouts

import qs.theme

// Search field for panels that take the keyboard. Arrow keys, Enter and Esc
// come out as signals; the list below handles them.
ColumnLayout {
    id: root

    property string placeholder: ""
    property string countText: ""
    readonly property string text: input.text

    signal moved(delta: int)
    signal accepted
    signal cancelled

    function reset(): void {
        input.text = "";
        input.forceActiveFocus();
    }

    Layout.fillWidth: true
    spacing: 10

    RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: 6
        Layout.rightMargin: 6
        spacing: 10

        Rectangle {
            implicitWidth: 14
            implicitHeight: 14
            radius: 4
            color: "transparent"
            border.width: 1.5
            border.color: Theme.textDim
        }

        TextInput {
            id: input

            Layout.fillWidth: true
            color: Theme.text
            selectionColor: Theme.accent
            font.family: Theme.font
            font.pixelSize: 13
            clip: true

            Keys.onUpPressed: root.moved(-1)
            Keys.onDownPressed: root.moved(1)
            Keys.onEscapePressed: root.cancelled()
            onAccepted: root.accepted()

            Label {
                anchors.fill: parent
                visible: input.text === ""
                text: root.placeholder
                color: Theme.textDim
                font.pixelSize: 13
            }
        }

        Label {
            text: root.countText
            color: Theme.textMuted
            font.pixelSize: Theme.smallFontSize
        }
    }

    Hairline {}
}
