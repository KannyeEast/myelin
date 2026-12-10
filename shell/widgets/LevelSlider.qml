import QtQuick
import QtQuick.Layouts

import qs.theme

// Labelled 0..1 slider; drag or click anywhere on the track.
ColumnLayout {
    id: root

    required property string label
    required property real value
    // A second, dimmer line under the label; hidden while empty
    property string detail: ""
    // Right of the label, e.g. "Muted" in place of the percentage
    property string valueText: Math.round(value * 100) + "%"

    signal moved(value: real)

    Layout.fillWidth: true
    spacing: 6

    RowLayout {
        Layout.fillWidth: true

        Label {
            Layout.fillWidth: true
            text: root.label
            color: Theme.textDim
            font.pixelSize: Theme.smallFontSize
        }

        Label {
            text: root.valueText
            color: Theme.textDim
            font.pixelSize: Theme.smallFontSize
        }
    }

    Label {
        Layout.fillWidth: true
        visible: root.detail !== ""
        text: root.detail
        color: Theme.textMuted
        font.pixelSize: Theme.smallFontSize
    }

    Item {
        id: track

        Layout.fillWidth: true
        implicitHeight: 14

        function moveTo(x: real): void {
            root.moved(Math.max(0, Math.min(1, x / width)));
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            height: 4
            radius: 2
            color: Theme.hairline

            Rectangle {
                // A level boosted above 1 by another mixer fills the track
                width: parent.width * Math.min(1, root.value)
                height: parent.height
                radius: 2
                color: Theme.accent
            }
        }

        MouseArea {
            anchors.fill: parent
            onPressed: mouse => track.moveTo(mouse.x)
            onPositionChanged: mouse => track.moveTo(mouse.x)
        }
    }
}
