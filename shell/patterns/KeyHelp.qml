pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.theme
import qs.widgets

// A panel's key help (F1 in the panel, or `?` where it types nothing: the
// launcher's empty app search): its keys under a "Keys" label, one line each,
// the keys in the mono font in a column as wide as the widest, what they do
// after them. `rows`: [{ keys, text }], made by the panel from its one list
// of keys. The panel shows it in place of its rows while open and closes it
// on any key.
Section {
    id: root

    property var rows: []

    readonly property int keysWidth: Math.ceil(rows.reduce((w, r) => Math.max(w, metrics.advanceWidth(r.keys)), 0))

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
