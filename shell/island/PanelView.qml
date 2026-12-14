import QtQuick
import QtQuick.Layouts

import qs.services
import qs.theme

// Base for the states that open a panel under the bar. Children are stacked in
// a padded column, and the panel is as tall as they need.
IslandView {
    id: root

    // Its id in the registry (shell/registry/Views.qml); IslandBody finds
    // the panel of a mode by it
    property string viewId: ""
    // What its dock icon shows of its state, in place of the registry's icon,
    // the dim ink and no count: { path, color, count, pulses }, each
    // optional (path: an Icons property; pulses: counts up to make the
    // count pulse once); null: the registry's icon as it is
    property var dockLive: null
    // false: no dock icon (IslandState.docked); the panel still opens by
    // keybind or IPC
    property bool docked: true
    default property alias content: column.data
    property int padding: Theme.panelPadding
    property alias spacing: column.spacing

    // Esc in a search panel (launcher.escape, the launcher and the
    // clipboard): "clear" empties the field first, "close" closes at once
    readonly property bool escClears: Settings.launcher.escape === "clear"
    // What Esc does there, for the key help
    readonly property string escText: escClears ? "Clear the field; close when empty" : "Close"

    // Esc on a search panel's `field` (a Field): its text goes, or on an
    // empty field (launcher.escape "close": always) the island closes
    function clearOrClose(field: var): void {
        if (escClears && field.text !== "")
            field.setText("");
        else
            IslandState.close();
    }

    // A list key on `count` rows from `index` (Field's moved): `select`
    // gets the new index. Up/Down (`wraps`) go round from the last row to
    // the first and back; the other keys don't (`select` clamps).
    function moveSelection(index: int, count: int, delta: int, wraps: bool, select: var): void {
        if (count > 0)
            select(wraps ? ((index + delta) % count + count) % count : index + delta);
    }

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
