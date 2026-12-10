pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.island
import qs.services
import qs.theme
import qs.widgets

// Sound: volume with mute and brightness sliders; under them the outputs to
// pick from (with more than one) and the apps playing audio, each with its own
// volume and mute. The two lists scroll within what is left of the panel's
// height, so the panel always fits the surface.
PanelView {
    id: root

    readonly property bool showSinks: Audio.sinks.length > 1
    readonly property bool showApps: Audio.readyStreams.length > 0
    // Height for the lists: the panel's maximum less the sliders above them
    // and one gap each
    readonly property real listRoom: Theme.panelMaxHeight - 2 * padding - volumeRow.implicitHeight - brightness.implicitHeight - 2 * spacing

    // A speaker, struck out while muted; a click toggles
    component MuteButton: Icon {
        id: button

        property bool muted: false

        signal toggled

        // Same strokes as the volume peek's icons
        path: muted ? "M3 6.2v3.6h2.4L8.8 13V3L5.4 6.2H3z M11 6l3.5 4 M14.5 6L11 10" : "M3 6.2v3.6h2.4L8.8 13V3L5.4 6.2H3z M11 5.6a3.4 3.4 0 0 1 0 4.8"
        color: muted ? Theme.textMuted : Theme.textDim

        TapHandler {
            onTapped: button.toggled()
        }
    }

    // App streams are bound only while this view is open
    Binding {
        target: Audio
        property: "streamsWanted"
        value: root.active
    }

    RowLayout {
        id: volumeRow

        Layout.fillWidth: true
        Layout.leftMargin: 6
        Layout.rightMargin: 6
        spacing: 10

        LevelSlider {
            label: "Volume"
            value: Audio.volume
            valueText: Audio.muted ? "Muted" : Math.round(value * 100) + "%"
            onMoved: value => Audio.setVolume(value)
        }

        MuteButton {
            visible: Audio.ready
            muted: Audio.muted
            onToggled: Audio.toggleMute()
        }
    }

    LevelSlider {
        id: brightness

        Layout.leftMargin: 6
        Layout.rightMargin: 6
        label: "Brightness"
        value: Brightness.level
        onMoved: value => Brightness.setLevel(value)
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

        ColumnLayout {
            id: listColumn

            width: lists.width
            spacing: 4

            SectionLabel {
                Layout.leftMargin: 6
                visible: root.showSinks
                text: "OUTPUT"
            }

            // The one in use is lit; a click makes another the default
            Repeater {
                model: ScriptModel {
                    values: root.showSinks ? Audio.sinks : []
                }

                ListRow {
                    id: sinkRow

                    required property var modelData

                    selected: modelData === Audio.sink
                    onClicked: Audio.setDefaultSink(modelData)

                    Label {
                        Layout.fillWidth: true
                        text: Audio.sinkName(sinkRow.modelData)
                    }
                }
            }

            SectionLabel {
                Layout.leftMargin: 6
                Layout.topMargin: root.showSinks ? 8 : 0
                visible: root.showApps
                text: "APPS"
            }

            Repeater {
                model: ScriptModel {
                    values: Audio.apps
                }

                RowLayout {
                    id: appRow

                    required property var modelData
                    readonly property bool muted: Audio.appMuted(modelData)

                    Layout.fillWidth: true
                    Layout.leftMargin: 6
                    Layout.rightMargin: 6
                    Layout.bottomMargin: 4
                    spacing: 10

                    LevelSlider {
                        label: appRow.modelData
                        detail: Audio.appDetail(appRow.modelData)
                        value: Audio.appVolume(appRow.modelData)
                        valueText: appRow.muted ? "Muted" : Math.round(value * 100) + "%"
                        onMoved: value => Audio.setAppVolume(appRow.modelData, value)
                    }

                    MuteButton {
                        muted: appRow.muted
                        onToggled: Audio.setAppMuted(appRow.modelData, !appRow.muted)
                    }
                }
            }
        }
    }
}
