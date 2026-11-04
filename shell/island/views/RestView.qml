import QtQuick

import qs.island
import qs.theme
import qs.widgets

// Rest: a thin notch at the top edge with the workspace dots. Hover shows the bar.
IslandView {
    id: root

    required property string output

    attached: true
    radius: Theme.restRadius
    implicitWidth: dots.implicitWidth + 2 * Theme.restPadding
    implicitHeight: Theme.restHeight

    WorkspaceDots {
        id: dots

        anchors.centerIn: parent
        output: root.output
        dotSize: Theme.restDotSize
        spacing: 5
    }
}
