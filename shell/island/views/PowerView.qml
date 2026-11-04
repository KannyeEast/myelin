pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.island
import qs.services
import qs.theme
import qs.widgets

// Power: inline actions.
PanelView {
    padding: 8

    RowLayout {
        Layout.fillWidth: true
        spacing: 2

        Repeater {
            model: Power.actions

            ListRow {
                id: action

                required property var modelData

                sidePadding: 6
                onClicked: {
                    Power.run(modelData.id);
                    IslandState.close();
                }

                Label {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: action.modelData.label
                    color: action.modelData.danger ? Theme.accent : Theme.text
                    font.pixelSize: Theme.smallFontSize
                    font.weight: Font.DemiBold
                }
            }
        }
    }
}
