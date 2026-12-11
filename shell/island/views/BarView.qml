pragma ComponentBehavior: Bound

import QtQuick

import qs.island
import qs.services
import qs.theme
import qs.widgets

// Normal bar: three zones of parts (bar.left, bar.center, bar.right: the
// workspace dots, the clock, the battery, the tray) over the synth. The state
// icons live in the dock under it.
IslandView {
    id: root

    required property string output

    // The parts by their names in the settings
    readonly property var parts: ({
            workspaces: workspacesPart,
            clock: clockPart,
            battery: batteryPart,
            tray: trayPart
        })

    // The centre zone stays centred, so the wider side sets the width on both sides
    implicitWidth: Math.max(Theme.barMinWidth, Math.max(Theme.clockWidth, centerZone.implicitWidth) + 2 * (Math.max(leftZone.implicitWidth, rightZone.implicitWidth) + Theme.barPadding))
    implicitHeight: Theme.barHeight
    radius: Theme.barRadius

    // A loaded part that has something to show (`shown`); a battery without
    // a battery, dots without workspaces and an empty tray take no room.
    // Takes var: the parts' own `shown` is unknown to the linter on Item.
    function shown(part: var): bool {
        return part !== null && part.shown;
    }

    // One zone: its parts in a row, in the order of the settings
    component Zone: Row {
        id: zone

        required property var names

        anchors.verticalCenter: parent.verticalCenter

        Repeater {
            model: zone.names

            Loader {
                required property string modelData

                anchors.verticalCenter: parent.verticalCenter
                sourceComponent: root.parts[modelData]
                visible: root.shown(item)
            }
        }
    }

    // The bar itself takes no clicks (owner): only the workspace dots and
    // the tray icons do
    Synth {
        // All the free space between the left and right zones
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.left: leftZone.right
        anchors.right: rightZone.left
        anchors.leftMargin: Theme.barGroupGap
        anchors.rightMargin: Theme.barGroupGap
        // Off: hidden, and cava doesn't run
        visible: Settings.bar.synth
        running: root.active && Settings.bar.synth
    }

    // Centred on the bar, whatever sits left and right of it
    Zone {
        id: centerZone

        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Theme.barGroupGap
        names: Settings.bar.center
    }

    Zone {
        id: leftZone

        anchors.left: parent.left
        anchors.leftMargin: Theme.barPadding
        spacing: 14
        names: Settings.bar.left
    }

    Zone {
        id: rightZone

        anchors.right: parent.right
        anchors.rightMargin: Theme.barPadding
        spacing: 10
        names: Settings.bar.right
    }

    Component {
        id: workspacesPart

        WorkspaceDots {
            readonly property bool shown: count > 0

            output: root.output
            interactive: true
        }
    }

    Component {
        id: clockPart

        Label {
            readonly property bool shown: true

            text: Clock.bar
            font.weight: Font.DemiBold
        }
    }

    // Only with a laptop battery: green on AC, red when low on battery
    Component {
        id: batteryPart

        Row {
            id: battery

            readonly property bool shown: Power.hasBattery
            readonly property color tint: Power.batteryLow ? Theme.bad : Power.charging ? Theme.ok : Theme.textDim

            spacing: 4

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                path: "M2.5 4.5h9a1 1 0 0 1 1 1v5a1 1 0 0 1-1 1h-9a1 1 0 0 1-1-1v-5a1 1 0 0 1 1-1z M14.5 6.8v2.4"
                color: battery.tint

                // Charge level, inside the outline
                Rectangle {
                    x: 3
                    y: 6
                    width: 8 * Power.batteryLevel
                    height: 4
                    radius: 0.5
                    color: battery.tint
                }
            }

            Label {
                anchors.verticalCenter: parent.verticalCenter
                text: Math.round(Power.batteryLevel * 100) + "%"
                color: battery.tint
                font.pixelSize: Theme.smallFontSize
            }
        }
    }

    // The tray icons, 10 apart like the right zone's parts
    Component {
        id: trayPart

        Row {
            readonly property bool shown: icons.count > 0

            spacing: 10

            Repeater {
                id: icons

                model: Tray.shown

                TrayItem {
                    required property var modelData
                    item: modelData
                }
            }
        }
    }
}
