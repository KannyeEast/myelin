pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower

import qs.island
import qs.services
import qs.theme
import qs.widgets

// Power: profile switcher (when power-profiles-daemon runs), inline actions.
PanelView {
    padding: 8

    RowLayout {
        Layout.fillWidth: true
        visible: Power.profilesAvailable
        spacing: 2

        Repeater {
            model: [
                { value: PowerProfile.PowerSaver, label: "Saver" },
                { value: PowerProfile.Balanced, label: "Balanced" },
                { value: PowerProfile.Performance, label: "Performance" }
            ].filter(p => p.value !== PowerProfile.Performance || Power.hasPerformance)

            ListRow {
                id: profile

                required property var modelData

                // Same width for every entry, whatever its label
                Layout.preferredWidth: 1
                sidePadding: 6
                selected: Power.profile === modelData.value
                // Stays open: the highlight shows the switch took
                onClicked: Power.setProfile(modelData.value)

                Label {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: profile.modelData.label
                    color: profile.selected ? Theme.accent : Theme.text
                    font.pixelSize: Theme.smallFontSize
                    font.weight: Font.DemiBold
                }
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 2

        Repeater {
            model: Power.actions

            ListRow {
                id: action

                required property var modelData

                // Same width for every entry, whatever its label
                Layout.preferredWidth: 1
                sidePadding: 6
                // Close first: the focus goes back to where it was taken from
                // before the lock (niri refuses focus moves while locked)
                onClicked: {
                    const id = modelData.id;
                    IslandState.close();
                    Power.run(id);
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
