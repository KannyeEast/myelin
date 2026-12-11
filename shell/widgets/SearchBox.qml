import QtQuick
import QtQuick.Layouts

import qs.theme

// Search field for panels that take the keyboard. Keys for the list below come
// out as signals: Up/Down, Ctrl+P/Ctrl+N and Shift+Tab/Tab move by one,
// PageUp/PageDown by a page, Enter accepts (Shift+Enter is its own signal), Esc
// cancels. Right at the end of the text (nothing selected) goes `forward`;
// Left goes `back` only while `backOnLeft` is set. Otherwise the field keeps
// Left and Right for moving the cursor. A panel's own keys go to `keyFilter`
// first.
ColumnLayout {
    id: root

    property string placeholder: ""
    property string countText: ""
    readonly property string text: input.text
    // Left goes to the list instead of the cursor (a sub-list is open)
    property bool backOnLeft: false
    // function(event): true when the panel took the key (e.g. Alt+P); it runs
    // before the keys above
    property var keyFilter: null

    signal moved(delta: int)
    signal paged(delta: int)
    signal accepted
    signal shiftAccepted
    signal cancelled
    signal forward
    signal back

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

            // All in one handler, which runs before the field's own: Enter
            // isn't left to the field's accepted(), which would fire on
            // Shift+Enter too, and Tab must not move the focus away
            Keys.onPressed: event => {
                const ctrl = event.modifiers & Qt.ControlModifier;
                const shift = event.modifiers & Qt.ShiftModifier;
                event.accepted = true;
                if (root.keyFilter && root.keyFilter(event))
                    return;
                if (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab || ctrl && event.key === Qt.Key_P)
                    root.moved(-1);
                else if (event.key === Qt.Key_Down || event.key === Qt.Key_Tab || ctrl && event.key === Qt.Key_N)
                    root.moved(1);
                else if (event.key === Qt.Key_PageUp)
                    root.paged(-1);
                else if (event.key === Qt.Key_PageDown)
                    root.paged(1);
                else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                    shift ? root.shiftAccepted() : root.accepted();
                else if (event.key === Qt.Key_Escape)
                    root.cancelled();
                else if (event.key === Qt.Key_Right && !shift && input.cursorPosition === input.length && input.selectedText === "")
                    root.forward();
                else if (event.key === Qt.Key_Left && !shift && root.backOnLeft)
                    root.back();
                else
                    event.accepted = false;
            }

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
