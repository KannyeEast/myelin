pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.island
import qs.services
import qs.theme
import qs.widgets

// Clipboard: searchable history, Enter or click copies an entry.
PanelView {
    id: root

    readonly property var results: Clipboard.search(search.text)
    property int selected: 0

    function copy(entry: var): void {
        Clipboard.copy(entry);
        IslandState.close();
    }

    wantsKeyboard: true
    onActiveChanged: if (active) search.reset()
    onResultsChanged: selected = 0

    SearchBox {
        id: search

        placeholder: "Search clipboard"
        countText: String(root.results.length)
        onMoved: delta => root.selected = Math.max(0, Math.min(root.results.length - 1, root.selected + delta))
        onAccepted: if (root.results.length > 0) root.copy(root.results[root.selected])
        onCancelled: IslandState.close()
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 2

        Repeater {
            model: root.results

            ListRow {
                id: row

                required property var modelData
                required property int index

                selected: index === root.selected
                onClicked: root.copy(modelData)

                Label {
                    Layout.fillWidth: true
                    text: row.modelData.text
                }

                Label {
                    text: row.modelData.kind
                    color: Theme.textMuted
                    font.pixelSize: Theme.tinyFontSize
                }
            }
        }
    }
}
