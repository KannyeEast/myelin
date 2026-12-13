import QtQuick
import QtQuick.Layouts

import qs.theme

// Base for the states that open a panel under the bar. Children are stacked in
// a padded column, and the panel is as tall as they need.
IslandView {
    id: root

    // Its id in the registry (shell/registry/Views.qml); IslandBody finds
    // the panel of a mode by it
    property string viewId: ""
    default property alias content: column.data
    property int padding: Theme.panelPadding
    property alias spacing: column.spacing

    width: parent ? parent.width : 0
    implicitHeight: column.implicitHeight + 2 * padding

    ColumnLayout {
        id: column

        x: root.padding
        y: root.padding
        width: root.width - 2 * root.padding
        spacing: Theme.panelGap
    }
}
