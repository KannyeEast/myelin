import QtQuick
import QtQuick.Layouts

import qs.theme
import qs.widgets

// A section: its label (theme.labels: a bold heading in ink at the body
// size, the title as written, in sentence case; or with "caps" upper case,
// small, letter-spaced, inkMuted; the gaps of Theme.sectionGapAbove and
// sectionGapBelow around it, none above with `first`), optional `trailing` items on the label's line (e.g. "Clear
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
            text: Theme.capsLabels ? root.title.toUpperCase() : root.title
            textFormat: Text.PlainText
            color: Theme.capsLabels ? Theme.inkMuted : Theme.ink
            font.pixelSize: Theme.capsLabels ? Theme.tinyFontSize : Theme.fontSize
            font.weight: Theme.capsLabels ? Font.DemiBold : Font.Bold
            font.letterSpacing: Theme.capsLabels ? 0.12 * Theme.tinyFontSize : 0
        }

        RowLayout {
            id: trailingRow

            // Only as wide as its items (a nested layout fills by default)
            Layout.fillWidth: false
            spacing: Theme.gap
        }
    }

    ColumnLayout {
        id: body

        Layout.fillWidth: true
        visible: children.length > 0
        spacing: Theme.rowGap
    }
}
