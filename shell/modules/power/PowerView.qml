pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower

import qs.controls
import qs.island
import qs.lib
import qs.services
import qs.theme
import qs.widgets

// Power: the battery line (a battery present: its level, red below
// battery.low on battery, and UPower's time left or until full), the profile
// switcher (when power-profiles-daemon runs), the actions power.actions
// names as tiles, in its order. Awake (Idle.keepAwake) is a toggle, lit
// while on, and keeps the panel open; a click on any other runs it.
PanelView {
    id: root

    readonly property var profiles: [
        {
            value: PowerProfile.PowerSaver,
            label: "Saver",
            icon: Icons.leaf
        },
        {
            value: PowerProfile.Balanced,
            label: "Balanced",
            icon: Icons.scale
        },
        {
            value: PowerProfile.Performance,
            label: "Performance",
            icon: Icons.gauge
        }
    ].filter(p => p.value !== PowerProfile.Performance || Power.hasPerformance)
    readonly property var icons: ({
            awake: Icons.coffee,
            lock: Icons.lock,
            sleep: Icons.moon,
            restart: Icons.rotateCcw,
            shutdown: Icons.power,
            logout: Icons.logOut
        })
    // After the level: "about 3 h 10 min left", "charging · full in about
    // 40 min"; without UPower's estimate nothing on battery, "on AC" plugged in
    readonly property string batteryDetail: Battery.charging ? (Battery.timeToFull > 0 ? "charging · full in about " + Format.duration(Battery.timeToFull) : "on AC") : Battery.timeToEmpty > 0 ? "about " + Format.duration(Battery.timeToEmpty) + " left" : ""

    // The battery line over the profiles
    ColumnLayout {
        Layout.fillWidth: true
        visible: Battery.present || Power.profilesAvailable
        spacing: Theme.gap

        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: Theme.batteryLineHeight
            Layout.leftMargin: Theme.batteryLineInset
            Layout.rightMargin: Theme.batteryLineInset
            visible: Battery.present
            spacing: Theme.rowPadding

            Icon {
                implicitWidth: Theme.iconMedium
                implicitHeight: Theme.iconMedium
                path: Battery.charging ? Icons.batteryCharging : Icons.battery
                color: Battery.charging ? Theme.good : Theme.inkDim
            }

            Label {
                text: Format.percent(Battery.batteryLevel)
                color: Battery.batteryLow ? Theme.bad : Theme.ink
                tabular: true
            }

            Label {
                Layout.fillWidth: true
                text: root.batteryDetail
                color: Theme.inkDim
                font.pixelSize: Theme.smallFontSize
            }
        }

        // Stays open: the raised segment shows the switch took
        Segmented {
            Layout.fillWidth: true
            Layout.leftMargin: Theme.gapTight
            Layout.rightMargin: Theme.gapTight
            visible: Power.profilesAvailable
            stretch: true
            model: root.profiles
            current: root.profiles.findIndex(p => p.value === Power.profile)
            onPicked: index => Power.setProfile(root.profiles[index].value)
        }
    }

    // The tiles power.actions names; none, no row
    RowLayout {
        Layout.fillWidth: true
        visible: Power.actions.length > 0
        spacing: Theme.gap

        Repeater {
            model: Power.actions

            Tile {
                id: tile

                required property var modelData
                readonly property bool awake: modelData.id === "awake"

                text: modelData.label
                icon: root.icons[modelData.id] ?? Icons.power
                checkable: awake
                lit: awake && Idle.keepAwake
                onClicked: {
                    if (tile.awake) {
                        Idle.keepAwake = !Idle.keepAwake;
                        return;
                    }
                    // Close first: the focus goes back to where it was taken
                    // from before the lock (niri refuses focus moves while
                    // locked)
                    const id = tile.modelData.id;
                    IslandState.close();
                    Power.run(id);
                }

                CaptionSource {
                    hovered: tile.awake && tile.hovered
                    icon: Icons.coffee
                    name: "Keep awake"
                    detail: Idle.keepAwake ? "on" : "off"
                }
            }
        }
    }
}
