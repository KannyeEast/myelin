import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.lib
import qs.theme

// A panel's list of rows in a ColumnLayout: as tall as its rows, never past
// `room` (the height left for it) nor `maxRows` one-line rows (0: no such
// cap), then it scrolls under a ScrollFade. `values` are the rows; they are
// compared by identity, so a row that stays the same object keeps its
// delegate while the list changes and only moves. The view sets `delegate`
// and `visible`, and may declare more children (HoverSelect). reveal()
// brings a row into view, again once it has grown.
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

    // The row reveal() brought into view, its index and the room past it:
    // shown again when the row grows (a row that opens when selected has
    // its height only once the layout ran). The user scrolling or a new
    // list drops it.
    property Item revealedRow: null
    property int revealedIndex: -1
    property real revealedAhead: 0

    // Row `index` in view; `ahead` (a move key): Theme.scrollAhead
    // one-line rows past it too
    function reveal(index: int, ahead: bool): void {
        revealedAhead = ahead ? Theme.scrollAheadOneLine : 0;
        revealedIndex = index;
        Reveal.index(root, index, revealedAhead);
        revealedRow = itemAtIndex(index);
    }

    onMovementStarted: revealedRow = null
    onValuesChanged: revealedRow = null

    Connections {
        target: root.revealedRow

        function onHeightChanged(): void {
            Reveal.index(root, root.revealedIndex, root.revealedAhead);
        }
    }

    ScrollFade {
        flick: root
    }
}
