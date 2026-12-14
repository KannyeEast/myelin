import QtQuick
import QtQuick.Layouts

import qs.theme
import qs.widgets

// A text field: an optional leading glyph, the text (a placeholder while
// empty), an optional `note` on the right (a muted word about the list, e.g.
// "Not recording"), with `password` an eye button that shows the text
// (hidden again when the field hides), and at the end the `trailing` item (a
// control for the list under the field, e.g. the clipboard's trash).
// `underline`: a hairline under it (search fields over a list). `boxed`:
// a rounded box with a border, in the accent while it has the focus and
// takes typing (a form's field). `chip`: a back chip in place of the glyph
// (the launcher's app whose actions show); a click on it goes `back`.
//
// Enter emits `accepted`, Esc `cancelled`. With `listKeys` (a search field
// over a list) the keys for the list come out as signals too: Up/Down,
// Ctrl+P/Ctrl+N, Ctrl+K/Ctrl+J and Shift+Tab/Tab move by one (`moved`;
// `wraps` is true for Up/Down only: a list may wrap round on those; Ctrl+K
// no longer deletes to the end of the text), PageUp/PageDown by a page,
// Shift+Enter is `shiftAccepted`, Right at the end of the text (nothing
// selected) goes `forward`, Delete there (no modifier) is `deleteItem`
// (elsewhere it deletes text as usual); Left at the start of the text (nothing
// selected) goes `back` while `backOnLeft` is set, Backspace on an empty
// field while `backOnEmpty` is; a panel's own keys go to `keyFilter` first
// (the launcher takes Tab there to switch its mode). Without `listKeys`, Tab moves the focus as usual (a
// form). Ctrl+Tab and Ctrl+Shift+Tab go on unhandled (the island steps
// between panels with them). The root is a FocusScope: forceActiveFocus()
// puts the focus in the text.
FocusScope {
    id: root

    property alias text: input.text
    property alias readOnly: input.readOnly
    property alias maximumLength: input.maximumLength
    property string placeholder: ""
    // An Icons path before the text; "" for none
    property string glyph: ""
    // The glyph in the accent (the launcher's calculator and command modes)
    property bool glyphLit: false
    // Right of the text, in inkMuted; "" for none
    property string note: ""
    // Items at the row's end (a control)
    property alias trailing: trailingSlot.data
    // A back chip's text in place of the glyph; "" for none
    property string chip: ""
    property bool password: false
    property bool underline: false
    property bool boxed: false
    property bool listKeys: false
    // Left at the start of the text goes back (a sub-list is open)
    property bool backOnLeft: false
    // Backspace on an empty field goes back (a sub-list or a mode is open)
    property bool backOnEmpty: false
    // function(event): true when the panel took the key (e.g. Alt+P); it runs
    // before the keys above
    property var keyFilter: null
    // The password is shown in clear (the eye button)
    property bool revealed: false

    signal moved(delta: int, wraps: bool)
    signal paged(delta: int)
    signal accepted
    signal shiftAccepted
    signal cancelled
    signal forward
    signal back
    signal deleteItem

    // Replaces the text, cursor at its end (the launcher's mode switch)
    function setText(t: string): void {
        input.text = t;
        input.cursorPosition = input.length;
    }

    function reset(): void {
        input.text = "";
        input.forceActiveFocus();
    }

    // Focus with the whole text selected, so typing replaces it (a refused
    // password)
    function selectAll(): void {
        input.forceActiveFocus();
        input.selectAll();
    }

    // Keys are handled here, before the field's own: Enter isn't left to
    // the field's accepted(), which would fire on Shift+Enter too, and with
    // listKeys Tab must not move the focus away
    function press(event: var): void {
        const ctrl = event.modifiers & Qt.ControlModifier;
        const shift = event.modifiers & Qt.ShiftModifier;
        if (ctrl && (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab)) {
            event.accepted = false;
            return;
        }
        event.accepted = true;
        if (keyFilter && keyFilter(event))
            return;
        if (event.key === Qt.Key_Escape)
            cancelled();
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
            listKeys && shift ? shiftAccepted() : accepted();
        else if (!listKeys)
            event.accepted = false;
        else if (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab || ctrl && (event.key === Qt.Key_P || event.key === Qt.Key_K))
            moved(-1, event.key === Qt.Key_Up);
        else if (event.key === Qt.Key_Down || event.key === Qt.Key_Tab || ctrl && (event.key === Qt.Key_N || event.key === Qt.Key_J))
            moved(1, event.key === Qt.Key_Down);
        else if (event.key === Qt.Key_PageUp)
            paged(-1);
        else if (event.key === Qt.Key_PageDown)
            paged(1);
        else if (event.key === Qt.Key_Right && !shift && input.cursorPosition === input.length && input.selectedText === "")
            forward();
        else if (event.key === Qt.Key_Delete && !(event.modifiers & (Qt.ShiftModifier | Qt.ControlModifier | Qt.AltModifier)) && input.cursorPosition === input.length && input.selectedText === "")
            deleteItem();
        else if (event.key === Qt.Key_Left && !shift && backOnLeft && input.cursorPosition === 0 && input.selectedText === "")
            back();
        else if (event.key === Qt.Key_Backspace && backOnEmpty && input.length === 0)
            back();
        else
            event.accepted = false;
    }

    Layout.fillWidth: true
    implicitWidth: row.implicitWidth
    implicitHeight: underline ? Theme.fieldHeight : boxed ? Theme.fieldBoxHeight : row.implicitHeight

    onVisibleChanged: if (!visible)
        revealed = false

    Rectangle {
        anchors.fill: parent
        visible: root.boxed
        radius: Theme.fieldRadius
        color: Theme.fillSubtle
        border.width: 1
        border.color: input.activeFocus && !input.readOnly ? Theme.accent : Theme.border
    }

    RowLayout {
        id: row

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: root.underline ? Theme.gap : root.boxed ? Theme.rowPadding : 0
        anchors.rightMargin: root.underline ? Theme.gapTight : root.boxed ? Theme.gapTight : 0
        spacing: Theme.rowPadding

        Pill {
            visible: root.chip !== ""
            text: root.chip
            icon: Icons.chevronLeft
            lit: chipHover.hovered

            HoverHandler {
                id: chipHover
            }

            TapHandler {
                gesturePolicy: TapHandler.WithinBounds
                onTapped: root.back()
            }
        }

        Icon {
            visible: root.glyph !== "" && root.chip === ""
            implicitWidth: Theme.iconMedium
            implicitHeight: Theme.iconMedium
            path: root.glyph !== "" ? root.glyph : Icons.search
            color: root.glyphLit ? Theme.accentInk : Theme.inkDim
        }

        TextInput {
            id: input

            Layout.fillWidth: true
            // Room for the eye button's height, so the row doesn't jump
            Layout.minimumHeight: root.password ? Theme.iconButtonSize : 0
            focus: true
            activeFocusOnTab: !root.listKeys
            verticalAlignment: TextInput.AlignVCenter
            echoMode: root.password && !root.revealed ? TextInput.Password : TextInput.Normal
            color: Theme.ink
            selectionColor: Theme.selection
            selectedTextColor: Theme.ink
            font.family: Theme.font
            font.pixelSize: Theme.fontSize
            clip: true

            Keys.onPressed: event => root.press(event)

            Label {
                anchors.fill: parent
                visible: input.text === "" && root.placeholder !== ""
                verticalAlignment: Text.AlignVCenter
                text: root.placeholder
                color: Theme.inkMuted
            }
        }

        Label {
            visible: root.note !== ""
            text: root.note
            color: Theme.inkMuted
            font.pixelSize: Theme.smallFontSize
        }

        IconButton {
            visible: root.password
            icon: root.revealed ? Icons.eyeOff : Icons.eye
            name: root.revealed ? "Hide password" : "Show password"
            onClicked: root.revealed = !root.revealed
        }

        RowLayout {
            id: trailingSlot

            // Only as wide as its items (a nested layout fills by default);
            // out of the row while it has none
            Layout.fillWidth: false
            visible: children.length > 0
            spacing: Theme.rowPadding
        }
    }

    Hairline {
        anchors.bottom: parent.bottom
        width: parent.width
        visible: root.underline
    }
}
