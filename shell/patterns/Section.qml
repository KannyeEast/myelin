import QtQuick
import QtQuick.Layouts

import qs.theme
import qs.widgets

// A section: its label (upper case, small, spaced, inkMuted; the gaps of
// Theme.sectionGapAbove and sectionGapBelow around it, none above with
// `first`), optional `trailing` items on the label's line (e.g. "Clear
// all") and the content under it. Without content it is the label alone, for
// a list whose rows follow it (a ListView, a Repeater).
ColumnLayout {
    id: root

    property string title: ""
    // At the top of its block: no gap above the label
    property bool first: false
    property alias trailing: trailingRow.data
    default property alias content: body.data

    Layout.fillWidth: true
    spacing: 0

    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: root.first ? 0 : Theme.sectionGapAbove
        Layout.bottomMargin: Theme.sectionGapBelow
        Layout.leftMargin: Theme.rowPadding
        Layout.rightMargin: Theme.rowPadding
        spacing: Theme.rowPadding

        Label {
            Layout.fillWidth: true
            text: root.title.toUpperCase()
            textFormat: Text.PlainText
            color: Theme.inkMuted
            font.pixelSize: Theme.tinyFontSize
            font.weight: Font.DemiBold
            font.letterSpacing: 0.12 * Theme.tinyFontSize
        }

        RowLayout {
            id: trailingRow

            // Only as wide as its items (a nested layout fills by default)
            Layout.fillWidth: false
            spacing: 6
        }
    }

    ColumnLayout {
        id: body

        Layout.fillWidth: true
        visible: children.length > 0
        spacing: Theme.rowGap
    }
}
