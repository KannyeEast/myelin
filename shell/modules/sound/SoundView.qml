pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.island
import qs.patterns
import qs.theme

// Sound: volume with mute; under it the outputs to pick from (with more
// than one) and the apps playing audio, each with its own volume and mute.
// The two lists scroll within what is left of the panel's height, so the
// panel always fits the surface.
PanelView {
    id: root

    // The dock's speaker: struck out while muted
    dockLive: ({
            path: Audio.muted ? Icons.volumeX : Icons.volume2
        })

    readonly property bool showSinks: Audio.sinks.length > 1
    readonly property bool showApps: Audio.readyStreams.length > 0
    // Height for the lists: the panel's maximum less the volume above them
    // and the gap
    readonly property real listRoom: Theme.panelMaxHeight - 2 * padding - volumeRow.implicitHeight - spacing

    // App streams are bound only while this view is open
    Binding {
        target: Audio
        property: "streamsWanted"
        value: root.active
    }

    LevelRow {
        id: volumeRow

        title: "Volume"
        // The volume peek's icons; a click toggles mute
        icon: Audio.muted ? Icons.volumeX : Icons.volume2
        toggles: Audio.ready
        toggleName: Audio.muted ? "Unmute" : "Mute"
        value: Audio.volume
        muted: Audio.muted
        onMoved: value => Audio.setVolume(value)
        onToggled: Audio.toggleMute()
    }

    Flickable {
        id: lists

        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(contentHeight, root.listRoom)
        visible: root.showSinks || root.showApps
        clip: true
        contentHeight: listColumn.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height

        ScrollFade {
            flick: lists
        }

        ColumnLayout {
            id: listColumn

            width: lists.width
            spacing: Theme.rowGap

            Section {
                visible: root.showSinks
                first: true
                title: "Output"
            }

            // The one in use has the selection fill; a click makes another the default
            Repeater {
                model: ScriptModel {
                    values: root.showSinks ? Audio.sinks : []
                }

                ItemRow {
                    required property var modelData

                    title: Audio.sinkName(modelData)
                    selected: modelData === Audio.sink
                    onClicked: Audio.setDefaultSink(modelData)
                }
            }

            Section {
                visible: root.showApps
                first: !root.showSinks
                title: "Apps"
            }

            Repeater {
                model: ScriptModel {
                    values: Audio.apps
                }

                LevelRow {
                    id: appRow

                    required property var modelData

                    title: modelData
                    subtitle: Audio.appDetail(modelData)
                    icon: muted ? Icons.volumeX : Icons.volume2
                    toggles: true
                    toggleName: muted ? "Unmute" : "Mute"
                    value: Audio.appVolume(modelData)
                    muted: Audio.appMuted(modelData)
                    onMoved: value => Audio.setAppVolume(appRow.modelData, value)
                    onToggled: Audio.setAppMuted(appRow.modelData, !appRow.muted)
                }
            }
        }
    }
}
