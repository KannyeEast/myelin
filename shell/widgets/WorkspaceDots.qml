pragma ComponentBehavior: Bound

import QtQuick

import qs.services
import qs.theme

// One dot per niri workspace on an output; the active one is a wider accent pill.
Row {
    id: root

    required property string output
    // Clicking a dot focuses its workspace
    property bool interactive: false
    property int dotSize: 5
    property color activeColor: Theme.accent

    readonly property var workspaces: Niri.workspacesOn(output)
    readonly property int count: workspaces.length

    spacing: 5

    Repeater {
        model: root.workspaces

        Rectangle {
            id: dot

            required property var modelData

            anchors.verticalCenter: parent.verticalCenter
            width: dot.modelData.is_active ? root.dotSize * 3 : root.dotSize
            height: root.dotSize
            radius: height / 2
            color: dot.modelData.is_active ? root.activeColor : dot.modelData.is_urgent ? Theme.text : Theme.dotIdle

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
                onTapped: Niri.focusWorkspace(dot.modelData.id)
            }
        }
    }
}
