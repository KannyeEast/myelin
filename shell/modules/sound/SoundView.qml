pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.island
import qs.modules.display
import qs.patterns
import qs.services
import qs.theme

// Sound: volume with mute, a brightness slider per display (the display
// module's Brightness, while that module is on: the built-in panel, DDC
// monitors) and one for the keyboard light; under them the outputs to pick
// from (with more than one) and the apps playing audio, each with its own
// volume and mute. The two lists scroll within what is left of the panel's
// height, so the panel always fits the surface.
PanelView {
    id: root

    // The dock's speaker: struck out while muted
    dockLive: ({
            path: Audio.muted ? Icons.volumeX : Icons.volume2
        })

    readonly property bool showSinks: Audio.sinks.length > 1
    readonly property bool showApps: Audio.readyStreams.length > 0
    // The display module is on. Every use of Brightness here asks this
    // first, so the singleton is never created while that module is off.
    readonly property bool displayOn: Settings.moduleOn("display")
    // The displays and the keyboard light, none while display is off
    readonly property var displays: displayOn ? Brightness.displays : []
    readonly property var keyboardLight: displayOn ? Brightness.keyboard : null
    // Not `brightness.visible`: that reads false while the view itself is
    // hidden (opacity 0 before its fade-in), though the column still counts it
    readonly property bool showBrightness: displays.length > 0 || keyboardLight !== null
    // Height for the lists: the panel's maximum less the sliders above them
    // and one gap each
    readonly property real listRoom: Theme.panelMaxHeight - 2 * padding - volumeRow.implicitHeight - (showBrightness ? brightness.implicitHeight + spacing : 0) - spacing

    // App streams are bound only while this view is open
    Binding {
        target: Audio
        property: "streamsWanted"
        value: root.active
    }

    // DDC monitors are read again when the view opens (they aren't polled)
    Binding {
        target: root.displayOn ? Brightness : null
        property: "viewing"
        value: root.active
    }

    // A brightness slider moved
    function setBrightness(device: var, level: real): void {
        if (root.displayOn)
            Brightness.setLevel(device, level);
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

    // One slider per display ("Brightness" alone with one, else with the
    // display's name), then the keyboard light; none without any. A drag
    // is sent as fast as the display takes it (Brightness coalesces).
    ColumnLayout {
        id: brightness

        Layout.fillWidth: true
        visible: root.showBrightness
        spacing: Theme.panelGap

        Repeater {
            model: ScriptModel {
                values: root.displays
            }

            LevelRow {
                id: display

                required property var modelData

                title: root.displays.length > 1 ? "Brightness · " + display.modelData.label : "Brightness"
                icon: Icons.sun
                value: display.modelData.level
                onMoved: value => root.setBrightness(display.modelData, value)
            }
        }

        LevelRow {
            visible: root.keyboardLight !== null
            title: "Keyboard light"
            icon: Icons.keyboard
            value: root.keyboardLight?.level ?? 0
            onMoved: value => root.setBrightness(root.keyboardLight, value)
        }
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
