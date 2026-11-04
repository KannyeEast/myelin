import QtQuick

import qs.island
import qs.services
import qs.theme
import qs.widgets

// Normal bar: workspaces, clock over the synth, tray. The status icons live in
// the dock under it.
IslandView {
    id: root

    required property string output

    // The clock stays centred, so the wider side sets the width on both sides
    implicitWidth: Math.max(Theme.barMinWidth, Theme.clockWidth + 2 * (Math.max(leftGroup.implicitWidth, rightGroup.implicitWidth) + Theme.barPadding))
    implicitHeight: Theme.barHeight
    radius: Theme.barRadius

    // Scrolling over the bar walks through the states, one per wheel notch
    property real wheelDelta: 0

    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            root.wheelDelta += event.angleDelta.y;
            if (Math.abs(root.wheelDelta) >= 120) {
                IslandState.step(root.wheelDelta < 0 ? 1 : -1);
                root.wheelDelta = 0;
            }
        }
    }

    Synth {
        // All the free space between the dots and the tray
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.left: leftGroup.right
        anchors.right: rightGroup.left
        anchors.leftMargin: Theme.barGroupGap
        anchors.rightMargin: Theme.barGroupGap
        running: root.active && Media.playing
    }

    // Centred on the bar, whatever sits left and right of it
    Column {
        anchors.centerIn: parent
        spacing: 1

        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Clock.time + " · " + Clock.date
            font.weight: Font.DemiBold

            TapHandler {
                onTapped: IslandState.close()
            }
        }

        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(implicitWidth, Theme.clockWidth - 16)
            visible: Media.playing
            text: Media.title + " · " + Media.artist
            color: Theme.textDim
            font.pixelSize: Theme.tinyFontSize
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

        Repeater {
            model: Tray.items

            TrayItem {
                required property var modelData
                item: modelData
            }
        }
    }
}
