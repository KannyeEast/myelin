pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.theme
import qs.widgets

// A panel's key help: its keys under a "Keys" label, one line each, the keys
// in the mono font in a column as wide as the widest, what they do after
// them. `rows`: [{ keys, text }], made by the panel from its one list of
// keys. Shown while `open`; the panel hides its rows meanwhile and passes
// its keys through keys() first: F1 opens it, so does `?` where the panel
// says it types nothing (an empty search); while open any key closes it.
Section {
    id: root

    property var rows: []
    property bool open: false
    readonly property list<int> modifierKeys: [Qt.Key_Shift, Qt.Key_Control, Qt.Key_Alt, Qt.Key_AltGr, Qt.Key_Meta, Qt.Key_Super_L, Qt.Key_Super_R]

    // A key of the panel's field, before the field acts on it; true when it
    // was the help's: F1 (or `?` with `questionOpens`) opening it, or any key
    // closing it, except a printable character without Ctrl or Alt: that one
    // closes it and goes on into the field as typing. Delete ("\x7f"), Esc,
    // the arrows and chords only close it, so nothing acts on the hidden rows.
    // A modifier pressed alone (the start of a chord, or Shift for `?`)
    // leaves it as it is.
    function keys(event: var, questionOpens: bool): bool {
        if (modifierKeys.includes(event.key))
            return false;
        const ask = event.key === Qt.Key_F1 || questionOpens && event.text === "?";
        if (open) {
            open = false;
            const types = event.text >= " " && event.text !== "\x7f" && (event.modifiers & (Qt.ControlModifier | Qt.AltModifier)) === 0;
            return ask || !types;
        }
        if (ask)
            open = true;
        return ask;
    }

    readonly property int keysWidth: Math.ceil(rows.reduce((w, r) => Math.max(w, metrics.advanceWidth(r.keys)), 0))

    visible: open
    first: true
    title: "Keys"

    FontMetrics {
        id: metrics

        font.family: Theme.monoFont
        font.pixelSize: Theme.smallFontSize
    }

    Repeater {
        model: root.rows

        delegate: RowLayout {
            id: line

            required property var modelData

            Layout.fillWidth: true
            Layout.preferredHeight: Theme.keyRowHeight
            Layout.leftMargin: Theme.rowPadding
            Layout.rightMargin: Theme.rowPadding
            spacing: Theme.gapLarge

            Label {
                Layout.preferredWidth: root.keysWidth
                mono: true
                text: line.modelData.keys
                textFormat: Text.PlainText
                color: Theme.inkDim
                font.pixelSize: Theme.smallFontSize
            }

            Label {
                Layout.fillWidth: true
                text: line.modelData.text
                textFormat: Text.PlainText
                font.pixelSize: Theme.smallFontSize
            }
        }
    }
}
