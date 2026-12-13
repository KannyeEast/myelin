pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower

import qs.controls
import qs.island
import qs.services
import qs.theme

// Power: profile switcher (when power-profiles-daemon runs), the actions as
// tiles; a click runs one.
PanelView {
    id: root

    readonly property var profiles: [
        {
            value: PowerProfile.PowerSaver,
            label: "Saver"
        },
        {
            value: PowerProfile.Balanced,
            label: "Balanced"
        },
        {
            value: PowerProfile.Performance,
            label: "Performance"
        }
    ].filter(p => p.value !== PowerProfile.Performance || Power.hasPerformance)
    readonly property var icons: ({
            lock: Icons.lock,
            sleep: Icons.moon,
            restart: Icons.rotateCcw,
            shutdown: Icons.power,
            logout: Icons.logOut
        })

    padding: Theme.gapMedium

    // Stays open: the raised segment shows the switch took
    Segmented {
        Layout.fillWidth: true
        visible: Power.profilesAvailable
        stretch: true
        model: root.profiles.map(p => p.label)
        current: root.profiles.findIndex(p => p.value === Power.profile)
        onPicked: index => Power.setProfile(root.profiles[index].value)
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Theme.gapTight

        Repeater {
            model: Power.actions

            Tile {
                required property var modelData

                text: modelData.label
                icon: root.icons[modelData.id] ?? Icons.power
                // Close first: the focus goes back to where it was taken from
                // before the lock (niri refuses focus moves while locked)
                onClicked: {
                    const id = modelData.id;
                    IslandState.close();
                    Power.run(id);
                }
            }
        }
    }
}
