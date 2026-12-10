import QtQuick

import qs.island
import qs.services
import qs.theme
import qs.widgets

// Normal bar: workspaces, clock over the synth, battery, tray. The state icons
// live in the dock under it; a tap on the synth opens media.
IslandView {
    id: root

    required property string output

    // The clock stays centred, so the wider side sets the width on both sides
    implicitWidth: Math.max(Theme.barMinWidth, Theme.clockWidth + 2 * (Math.max(leftGroup.implicitWidth, rightGroup.implicitWidth) + Theme.barPadding))
    implicitHeight: Theme.barHeight
    radius: Theme.barRadius

    Synth {
        id: synth

        // All the free space between the dots and the tray
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.left: leftGroup.right
        anchors.right: rightGroup.left
        anchors.leftMargin: Theme.barGroupGap
        anchors.rightMargin: Theme.barGroupGap
        running: root.active

        // A tap on the synth opens the media state; the clock on top of it
        // keeps its own tap
        TapHandler {
            onTapped: eventPoint => {
                if (!clock.contains(clock.mapFromItem(synth, eventPoint.position)))
                    IslandState.open("media", false);
            }
        }
    }

    // Centred on the bar, whatever sits left and right of it
    Label {
        id: clock

        anchors.centerIn: parent
        text: Clock.time + " · " + Clock.date
        font.weight: Font.DemiBold

        TapHandler {
            onTapped: IslandState.close()
        }
    }

    Row {
        id: leftGroup

        anchors.left: parent.left
        anchors.leftMargin: Theme.barPadding
        anchors.verticalCenter: parent.verticalCenter
        spacing: 14

        WorkspaceDots {
            anchors.verticalCenter: parent.verticalCenter
            output: root.output
            interactive: true
            visible: count > 0
        }

    }

    Row {
        id: rightGroup

        anchors.right: parent.right
        anchors.rightMargin: Theme.barPadding
        anchors.verticalCenter: parent.verticalCenter
        spacing: 10

        // Only with a laptop battery: green on AC, red when low on battery
        Row {
            id: battery

            readonly property color tint: Power.batteryLow ? Theme.bad : Power.charging ? Theme.ok : Theme.textDim

            anchors.verticalCenter: parent.verticalCenter
            visible: Power.hasBattery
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

        Repeater {
            model: Tray.items

            TrayItem {
                required property var modelData
                item: modelData
            }
        }
    }
}
