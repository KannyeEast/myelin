pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.island
import qs.services
import qs.theme
import qs.widgets

// Notifications: history. Clicking one dismisses it.
PanelView {
    spacing: 6

    SectionLabel {
        Layout.leftMargin: 6
        text: "NOTIFICATIONS"
    }

    Repeater {
        model: Notifications.items

        ListRow {
            id: row

            required property var modelData

            color: Theme.rowHover
            onClicked: Notifications.dismiss(modelData.id)

            Rectangle {
                implicitWidth: 30
                implicitHeight: 30
                radius: 8
                color: row.modelData.color
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                RowLayout {
                    Layout.fillWidth: true

                    Label {
                        Layout.fillWidth: true
                        text: row.modelData.app
                        font.weight: Font.DemiBold
                    }
                    Label {
                        text: row.modelData.time
                        color: Theme.textMuted
                        font.pixelSize: Theme.tinyFontSize
                    }
                }

                Label {
                    Layout.fillWidth: true
                    text: row.modelData.summary
                    color: Theme.textDim
                    font.pixelSize: Theme.smallFontSize
                }
            }
        }
    }

    Label {
        Layout.leftMargin: 6
        visible: Notifications.items.length === 0
        text: "Nothing new"
        color: Theme.textMuted
        font.pixelSize: Theme.smallFontSize
    }
}
