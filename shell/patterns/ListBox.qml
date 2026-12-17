import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.theme

// A panel's list of rows in a ColumnLayout: as tall as its rows, never past
// `room` (the height left for it) nor `maxRows` one-line rows (0: no such
// cap), then it scrolls under a ScrollFade. `values` are the rows; they are
// compared by identity, so a row that stays the same object keeps its
// delegate while the list changes and only moves. The view sets `delegate`
// and `visible`, and may declare more children (HoverSelect).
ListView {
    id: root

    property var values: []
    property real room: Infinity
    property int maxRows: 0

    Layout.fillWidth: true
    Layout.preferredHeight: Math.min(contentHeight, room, maxRows > 0 ? maxRows * (Theme.rowHeight + Theme.rowGap) - Theme.rowGap : Infinity)
    clip: true
    spacing: Theme.rowGap
    boundsBehavior: Flickable.StopAtBounds

    model: ScriptModel {
        values: root.values
        comparisonMode: ObjectComparison.Identity
    }

    ScrollFade {
        flick: root
    }
}
