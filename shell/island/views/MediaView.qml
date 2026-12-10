pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets

import qs.island
import qs.services
import qs.theme
import qs.widgets

// Media: now playing, with elapsed and total time and a bar to seek on (when
// the player allows it). With more than one player, a list under it picks the
// one this view and its buttons control.
PanelView {
    id: root

    readonly property bool showPlayers: Media.players.length > 1
    // Height for the player list: the panel's maximum less the row above it
    // and its label, one gap each
    readonly property real listRoom: Theme.panelMaxHeight - 2 * padding - nowPlaying.implicitHeight - playersLabel.implicitHeight - 2 * spacing

    // m:ss, or h:mm:ss from an hour on
    function clock(seconds: real): string {
        const s = Math.floor(seconds);
        const h = Math.floor(s / 3600);
        const m = Math.floor(s / 60) % 60;
        const ss = String(s % 60).padStart(2, "0");
        return h > 0 ? `${h}:${String(m).padStart(2, "0")}:${ss}` : `${m}:${ss}`;
    }

    // The position moves only while it is on screen
    Binding {
        target: Media
        property: "watchPosition"
        value: root.active
    }

    RowLayout {
        id: nowPlaying

        Layout.fillWidth: true
        spacing: 14

        // Cover art; a plain tile while there is none or it is still loading
        ClippingRectangle {
            implicitWidth: 64
            implicitHeight: 64
            radius: 10
            color: Theme.rowHover

            Image {
                anchors.fill: parent
                source: Media.artUrl
                fillMode: Image.PreserveAspectCrop
                sourceSize.width: 128
                sourceSize.height: 128
                asynchronous: true
                visible: status === Image.Ready
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 6

            Label {
                Layout.fillWidth: true
                text: Media.available ? Media.title : "Nothing playing"
                font.pixelSize: 13
                font.weight: Font.DemiBold
            }

            Label {
                Layout.fillWidth: true
                text: Media.artist
                color: Theme.textDim
                font.pixelSize: Theme.smallFontSize
            }

            SeekBar {
                id: seekBar

                Layout.fillWidth: true
                value: Media.position
                seekable: Media.canSeek
                onSeeked: value => Media.seek(value * Media.length)
            }

            // Elapsed / total; while dragging, where the drag would land
            Label {
                Layout.fillWidth: true
                visible: Media.timed
                text: root.clock(seekBar.dragging ? seekBar.shown * Media.length : Media.elapsed) + " / " + root.clock(Media.length)
                color: Theme.textMuted
                font.pixelSize: Theme.smallFontSize
            }
        }

        RowLayout {
            spacing: 12

            Icon {
                path: "M12 3.5v9L5.5 8z M4 3.5v9"
                TapHandler {
                    onTapped: Media.previous()
                }
            }
            Icon {
                // Both centred on x = 8, so the toggle does not shift
                path: Media.playing ? "M5.5 3.5v9 M10.5 3.5v9" : "M4.5 3v10l7-5z"
                color: Theme.text
                strokeWidth: 1.8
                TapHandler {
                    onTapped: Media.togglePlaying()
                }
            }
            Icon {
                path: "M4 3.5v9L10.5 8z M12 3.5v9"
                TapHandler {
                    onTapped: Media.next()
                }
            }
        }
    }

    SectionLabel {
        id: playersLabel

        Layout.leftMargin: 6
        visible: root.showPlayers
        text: "PLAYERS"
    }

    // The current one is lit; a click makes another the current one
    ListView {
        id: playerList

        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(contentHeight, root.listRoom)
        visible: root.showPlayers
        clip: true
        spacing: 2
        boundsBehavior: Flickable.StopAtBounds

        model: ScriptModel {
            values: root.showPlayers ? Media.players : []
        }

        delegate: ListRow {
            id: playerRow

            required property var modelData

            width: playerList.width
            selected: modelData === Media.player
            onClicked: Media.select(modelData)

            Label {
                Layout.fillWidth: true
                text: Media.playerLabel(playerRow.modelData)
            }
        }
    }
}
