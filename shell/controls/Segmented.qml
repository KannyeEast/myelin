pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.theme
import qs.widgets

// One of a few values or views: a track with the chosen segment raised in
// the selection fill. `model`: labels, or { label, icon } (an Icons path).
// A click on a segment emits `picked(index)`; the view sets `current`.
// `stretch`: fills the width given, every segment as wide as the others.
Rectangle {
    id: root

    property var model: []
    property int current: 0
    property bool stretch: false

    signal picked(index: int)

    implicitWidth: segments.implicitWidth + 2 * 2 + 2
    implicitHeight: segments.implicitHeight + 2 * 2 + 2
    radius: Theme.segmentTrackRadius
    color: Theme.fillSubtle
    border.width: 1
    border.color: Theme.fillBorder
    opacity: enabled ? 1 : Theme.disabledOpacity

    Accessible.role: Accessible.PageTabList

    RowLayout {
        id: segments

        anchors.fill: parent
        anchors.margins: 3
        spacing: 2

        Repeater {
            model: root.model

            Rectangle {
                id: segment

                required property var modelData
                required property int index

                readonly property string label: typeof modelData === "string" ? modelData : modelData.label
                readonly property string icon: typeof modelData === "string" ? "" : modelData.icon ?? ""
                readonly property bool chosen: index === root.current

                Layout.fillWidth: root.stretch
                Layout.preferredWidth: root.stretch ? 1 : implicitWidth
                implicitWidth: content.implicitWidth + 2 * 10
                implicitHeight: Theme.controlHeight
                radius: Theme.segmentRadius
                color: chosen ? Theme.selection : "transparent"

                Accessible.role: Accessible.PageTab
                Accessible.name: label
                Accessible.selected: chosen

                HoverFill {
                    radius: segment.radius
                    color: tap.pressed ? Theme.pressShade : Theme.hover
                    shown: (hover.hovered || tap.pressed) && !segment.chosen
                }

                HoverHandler {
                    id: hover
                }

                TapHandler {
                    id: tap

                    gesturePolicy: TapHandler.WithinBounds
                    onTapped: root.picked(segment.index)
                }

                Row {
                    id: content

                    anchors.centerIn: parent
                    spacing: 6

                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: segment.icon !== ""
                        width: 12
                        height: 12
                        path: segment.icon !== "" ? segment.icon : Icons.x
                        color: segment.chosen ? Theme.accent : Theme.inkDim
                    }

                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        text: segment.label
                        elide: Text.ElideNone
                        color: segment.chosen ? Theme.ink : Theme.inkDim
                        font.pixelSize: Theme.smallFontSize
                    }
                }
            }
        }
    }
}
