pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.island
import qs.services
import qs.theme
import qs.widgets

// Launcher: type to search apps, arrows and Enter to start one.
PanelView {
    id: root

    readonly property var results: Apps.search(search.text)
    property int selected: 0

    function launch(entry: var): void {
        Apps.launch(entry);
        IslandState.close();
    }

    wantsKeyboard: true
    onActiveChanged: if (active) search.reset()
    onResultsChanged: selected = 0

    SearchBox {
        id: search

        placeholder: "Search apps"
        countText: root.results.length + " / " + Apps.entries.length
        onMoved: delta => root.selected = Math.max(0, Math.min(root.results.length - 1, root.selected + delta))
        onAccepted: if (root.results.length > 0) root.launch(root.results[root.selected])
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
                onClicked: root.launch(modelData)

                Rectangle {
                    implicitWidth: 26
                    implicitHeight: 26
                    radius: 7
                    color: row.modelData.color

                    Label {
                        anchors.centerIn: parent
                        text: row.modelData.name[0]
                        color: "#1b100b"
                        font.pixelSize: Theme.smallFontSize
                        font.weight: Font.Bold
                    }
                }

                Label {
                    Layout.fillWidth: true
                    text: row.modelData.name
                    font.pixelSize: 13
                }

                Label {
                    text: row.modelData.category
                    color: Theme.textMuted
                    font.pixelSize: Theme.smallFontSize
                }
            }
        }
    }
}
