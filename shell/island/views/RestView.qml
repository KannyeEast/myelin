import QtQuick

import qs.island
import qs.theme
import qs.widgets

// Rest: a thin notch at the top edge with the workspace dots (an empty notch
// without workspaces). Hover shows the bar.
IslandView {
    id: root

    required property string output

    attached: true
    radius: Theme.restRadius
    implicitWidth: dots.count > 0 ? dots.implicitWidth + 2 * Theme.restPadding : Theme.restEmptyWidth
    implicitHeight: Theme.restHeight

    WorkspaceDots {
        id: dots

        anchors.centerIn: parent
        output: root.output
        activeWidth: Theme.restDotActiveWidth
        dotSize: Theme.restDotSize
        spacing: Theme.restDotSpacing
    }
}
