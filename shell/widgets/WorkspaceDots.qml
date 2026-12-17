pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

import qs.services
import qs.theme

// One dot per workspace on an output (Compositor.workspacesOn: with
// workspaces.empty false only the ones with windows and the active one);
// the active one is a wider accent pill. An urgent workspace's dot turns
// ink and pulses once when it becomes urgent (Theme.pulseDuration: only
// with full motion). The `hovered` dot grows to `hoverScale` (the side
// strip's); the active pill keeps its size.
Row {
    id: root

    required property string output
    // Clicking a dot focuses its workspace
    property bool interactive: false
    property int dotSize: Theme.barDotSize
    // The active workspace's pill
    property int activeWidth: dotSize * 3
    property color activeColor: Theme.accent
    // The index of the dot under the pointer (-1: none) and how much it grows
    property int hovered: -1
    property real hoverScale: 1

    readonly property var workspaces: Compositor.workspacesOn(output)
    readonly property int count: workspaces.length

    spacing: Theme.barDotSpacing

    // The dot nearest to x (in this row), -1 without dots
    function indexAt(x: real): int {
        let best = -1;
        let dist = Infinity;
        for (let i = 0; i < dots.count; i++) {
            const dot = dots.itemAt(i);
            const d = dot ? Math.abs(dot.x + dot.width / 2 - x) : Infinity;
            if (d < dist) {
                best = i;
                dist = d;
            }
        }
        return best;
    }

    Repeater {
        id: dots

        // Keyed by id: a workspace keeps its dot while its state changes
        // (modelData follows), so the pulse and the width animation run on
        // the same item
        model: ScriptModel {
            values: root.workspaces
            objectProp: "id"
        }

        Rectangle {
            id: dot

            required property var modelData
            required property int index
            readonly property bool urgent: modelData.urgent

            onUrgentChanged: if (urgent && Theme.pulseDuration > 0)
                pulse.restart()

            anchors.verticalCenter: parent.verticalCenter
            width: dot.modelData.active ? root.activeWidth : root.dotSize
            height: root.dotSize
            radius: height / 2
            color: dot.modelData.active ? root.activeColor : dot.modelData.urgent ? Theme.ink : Theme.dotIdle

            Behavior on width {
                NumberAnimation {
                    duration: Theme.quickDuration
                    easing.type: Easing.OutCubic
                }
            }
            Behavior on color {
                ColorAnimation {
                    duration: Theme.quickDuration
                }
            }

            // The hover growth, apart from `scale` (the urgent pulse)
            transform: Scale {
                origin.x: dot.width / 2
                origin.y: dot.height / 2
                xScale: grown.value
                yScale: grown.value
            }

            QtObject {
                id: grown

                property real value: dot.index === root.hovered && !dot.modelData.active ? root.hoverScale : 1

                Behavior on value {
                    NumberAnimation {
                        duration: Theme.quickDuration
                        easing.type: Easing.OutCubic
                    }
                }
            }

            // 1 -> 1.8 -> 1 over pulseDuration
            SequentialAnimation {
                id: pulse

                NumberAnimation {
                    target: dot
                    property: "scale"
                    to: 1.8
                    duration: Theme.pulseDuration / 2
                    easing.type: Easing.OutCubic
                }
                NumberAnimation {
                    target: dot
                    property: "scale"
                    to: 1
                    duration: Theme.pulseDuration / 2
                    easing.type: Easing.InOutCubic
                }
            }

            TapHandler {
                enabled: root.interactive
                // Bigger target than the dot itself
                margin: Theme.dotHitMargin
                onTapped: Compositor.focusWorkspace(dot.modelData.id)
            }
        }
    }
}
