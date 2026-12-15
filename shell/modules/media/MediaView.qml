pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets

import qs.island
import qs.patterns
import qs.services
import qs.theme
import qs.widgets

import "Players.js" as Players

// Media: now playing, with elapsed and total time and a bar to seek on (when
// the player allows it). With more than one player, a list under it picks the
// one this view and its buttons control.
PanelView {
    id: root

    // A dock icon under dock.media "always", else only while a player exists
    // or this panel is open (it keeps its icon)
    docked: Settings.dock.media === "always" || Media.available || IslandState.mode === "media"

    readonly property var player: Media.player
    readonly property bool timed: Players.timed(player)
    // Seconds; 0 unless timed
    readonly property real length: timed ? player.length : 0
    readonly property real elapsed: timed ? Math.min(player.position, player.length) : 0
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
        spacing: Theme.gapWide

        // Cover art; a plain tile while there is none or it is still loading
        ClippingRectangle {
            implicitWidth: Theme.coverSize
            implicitHeight: Theme.coverSize
            radius: Theme.pictureRadius
            color: Theme.hover

            Image {
                anchors.fill: parent
                source: root.player ? root.player.trackArtUrl : ""
                fillMode: Image.PreserveAspectCrop
                sourceSize.width: 2 * Theme.coverSize
                sourceSize.height: 2 * Theme.coverSize
                asynchronous: true
                visible: status === Image.Ready
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Theme.gap

            Label {
                Layout.fillWidth: true
                text: root.player ? root.player.trackTitle : "Nothing playing"
                font.pixelSize: Theme.titleFontSize
                font.weight: Font.DemiBold
            }

            Label {
                Layout.fillWidth: true
                text: root.player ? root.player.trackArtist : ""
                color: Theme.inkDim
                font.pixelSize: Theme.smallFontSize
            }

            SeekBar {
                id: seekBar

                Layout.fillWidth: true
                value: root.timed ? root.elapsed / root.length : 0
                seekable: Players.can(root.player).seek
                onSeeked: value => Media.seek(value * root.length)
            }

            // Elapsed / total; while dragging, where the drag would land
            Label {
                Layout.fillWidth: true
                visible: root.timed
                text: root.clock(seekBar.dragging ? seekBar.shown * root.length : root.elapsed) + " / " + root.clock(root.length)
                color: Theme.inkMuted
                tabular: true
                font.pixelSize: Theme.smallFontSize
            }
        }

        RowLayout {
            spacing: Theme.gapLarge

            Icon {
                path: Icons.skipBack
                TapHandler {
                    onTapped: Media.previous()
                }
            }
            Icon {
                // The same box for both, so the toggle does not shift
                path: root.player?.isPlaying ? Icons.pause : Icons.play
                color: Theme.ink
                TapHandler {
                    onTapped: Media.togglePlaying()
                }
            }
            Icon {
                path: Icons.skipForward
                TapHandler {
                    onTapped: Media.next()
                }
            }
        }
    }

    Section {
        id: playersLabel

        visible: root.showPlayers
        title: "Players"
    }

    // The current one has the selection fill; a click makes another the current one
    ListView {
        id: playerList

        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(contentHeight, root.listRoom)
        visible: root.showPlayers
        clip: true
        spacing: Theme.rowGap
        boundsBehavior: Flickable.StopAtBounds

        model: ScriptModel {
            values: root.showPlayers ? Media.players : []
        }

        ScrollFade {
            flick: playerList
        }

        delegate: ItemRow {
            required property var modelData

            width: playerList.width
            title: modelData.trackTitle ? modelData.identity + " · " + modelData.trackTitle : modelData.identity
            selected: modelData === Media.player
            onClicked: Media.select(modelData)
        }
    }
}
