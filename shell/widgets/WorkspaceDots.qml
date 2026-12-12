pragma ComponentBehavior: Bound

import QtQuick

import qs.services
import qs.theme

// One dot per workspace on an output; the active one is a wider accent pill.
Row {
    id: root

    required property string output
    // Clicking a dot focuses its workspace
    property bool interactive: false
    property int dotSize: 5
    // The active workspace's pill
    property int activeWidth: dotSize * 3
    property color activeColor: Theme.accent

    readonly property var workspaces: Compositor.workspacesOn(output)
    readonly property int count: workspaces.length

    spacing: 5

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

        model: root.workspaces

        Rectangle {
            id: dot

            required property var modelData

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

            TapHandler {
                enabled: root.interactive
                // Bigger target than the dot itself
                margin: 6
                onTapped: Compositor.focusWorkspace(dot.modelData.id)
            }
        }
    }
}
