pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets

import qs.controls
import qs.island
import qs.patterns
import qs.services
import qs.theme
import qs.widgets

import "Players.js" as Players

// Media: one card for the current player (Media.player): its cover art (a
// plain tile with a music note without one; a click brings the player's
// window up and closes the island), the title (scrolls back and forth while
// it doesn't fit; without full motion it is cut short, and the pointer on it
// puts it whole in the bar's caption slot), artist · album, a seek bar with
// the elapsed time left and the total right (the pointer on it shows the time
// under it), or a LIVE tag without a length or for a stream playing at its
// length (see atEnd). Under it the player's name, or with several players a
// chip each (the current one lit, a dot on one playing in the background; a
// click makes it current); past media.players chips a "+n" chip opens the
// rest as the Players list under the card, each row with what it is on (a
// pick makes it current and closes the list). On the right previous,
// play/pause (the accent disc) and next; what the player can't do is dimmed
// and takes no clicks. Keys: Space plays or pauses, Left and Right seek by
// seekStep, Shift+Left and Right go to the previous and next track, Tab makes
// the next player current.
PanelView {
    id: root

    // A dock icon under dock.media "always", else only while a player exists
    // or this panel is open (it keeps its icon)
    docked: Settings.dock.media === "always" || Media.available || IslandState.mode === "media"

    readonly property var player: Media.player
    // The player reports a length now
    readonly property bool reports: Players.timed(player)
    // A player's metadata can drop out (a browser on a stream does every few
    // seconds; on an ad or a video switch it may not come back until play or
    // pause): no length, position 0. The length last reported holds for as
    // long as the track stays the same (by trackKey), and lengthHold ms more
    // after it changed; only then it counts as without one. The place shown
    // is the player's while it has one, else the last reported.
    readonly property int lengthHold: 3000
    property real heldLength: 0
    property real heldElapsed: 0
    // The trackKey heldLength was reported for
    property string heldKey: ""
    readonly property bool holding: !reports && heldLength > 0 && (heldKey === trackKey || holdTimer.running)
    // A stream that reports its running time as its length (a radio in a
    // browser) plays at or past its end: doing so for longer than lengthHold
    // makes it a stream, LIVE until the track or the player changes. A
    // track ends within a second of its end; one of 10 s or less never
    // counts (a short clip looping in a browser sits near its end too).
    // A report that puts the place back inside the track again (a replay, a
    // seek back, an ad over) ends it.
    readonly property bool atEnd: reports && player.isPlaying && player.length > 10 && player.position >= player.length - 2
    readonly property bool inside: reports && player.position < player.length - 2
    readonly property string trackKey: player ? player.dbusName + "\n" + player.trackTitle : ""
    // The trackKey found to be a stream; "" none
    property string streamTrack: ""
    readonly property bool stream: streamTrack !== "" && streamTrack === trackKey && !inside
    readonly property bool timed: (reports || holding) && !stream
    // Seconds; 0 unless timed
    readonly property real length: reports ? player.length : holding ? heldLength : 0
    readonly property real elapsed: reports ? Math.min(player.position, player.length) : holding ? (player.position > 0 ? Math.min(player.position, heldLength) : heldElapsed) : 0
    readonly property var can: Players.can(player, Media.windows)
    // The players as chips and the rest behind "+n"
    readonly property var split: Players.split(Media.players, player, Settings.valueAt("media.players"))
    // The Players list is open (closed whenever the view opens, and when no
    // player is left behind "+n")
    property bool moreOpen: false
    onSplitChanged: if (split.more.length === 0) moreOpen = false
    readonly property bool showMore: moreOpen && split.more.length > 0
    // Seconds the arrow keys seek
    readonly property int seekStep: 5
    // Height for the Players list: the panel's maximum less the card, the
    // footer and the list's label, one gap each
    readonly property real listRoom: Theme.panelMaxHeight - 2 * padding - card.implicitHeight - footer.implicitHeight - playersLabel.implicitHeight - 2 * spacing

    // What the player reports, kept while it reports (a length dropping to
    // 0 is no report, so it never overwrites the one to hold). Asks the
    // player itself: this runs from change handlers, where `reports` and
    // `length` may not have caught up with the change yet
    function keep(): void {
        if (Players.timed(player)) {
            heldLength = player.length;
            heldElapsed = Math.min(player.position, player.length);
            heldKey = player.dbusName + "\n" + player.trackTitle;
        }
    }
    onLengthChanged: keep()
    onElapsedChanged: keep()
    onReportsChanged: keep()
    // Another player: nothing of the last one holds or is a stream
    onPlayerChanged: {
        holdTimer.stop();
        heldLength = 0;
        streamTrack = "";
        keep();
    }

    onAtEndChanged: atEnd ? endTimer.restart() : endTimer.stop()
    onTrackKeyChanged: {
        // The held length outlives its track by lengthHold only (the player
        // asked, as in keep())
        if (!Players.timed(player) && heldLength > 0)
            holdTimer.restart();
        atEnd ? endTimer.restart() : endTimer.stop();
    }

    Timer {
        id: endTimer

        interval: root.lengthHold
        onTriggered: root.streamTrack = root.trackKey
    }

    // Running: a held length still counts for a track it wasn't reported
    // for (`holding`); it ends that by stopping, nothing to clear
    Timer {
        id: holdTimer

        interval: root.lengthHold
    }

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

    // The view takes the keyboard focus, for the keys below
    onActiveChanged: {
        if (active) {
            moreOpen = false;
            forceActiveFocus();
        }
    }

    Keys.onPressed: event => {
        if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))
            return;
        const shift = (event.modifiers & Qt.ShiftModifier) !== 0;
        const arrow = event.key === Qt.Key_Left || event.key === Qt.Key_Right;
        if (!arrow && !(event.key === Qt.Key_Space || event.key === Qt.Key_Tab) || shift && !arrow)
            return;
        event.accepted = true;
        // A held key seeks on; anything else happens once
        if (event.isAutoRepeat && !(arrow && !shift))
            return;
        const forward = event.key === Qt.Key_Right;
        if (event.key === Qt.Key_Space)
            Media.togglePlaying();
        else if (event.key === Qt.Key_Tab)
            Media.selectNext();
        else if (shift)
            forward ? Media.next() : Media.previous();
        else
            Media.seekBy(forward ? seekStep : -seekStep);
    }

    // A footer button: previous, play/pause (`primary`: the accent disc) or
    // next
    component Transport: Rectangle {
        id: button

        required property string icon
        property string name: ""
        property bool primary: false

        signal clicked

        implicitWidth: primary ? Theme.playButtonSize : Theme.iconButtonSize
        implicitHeight: implicitWidth
        radius: width / 2
        color: primary ? Theme.accent : "transparent"
        // What the player can't do (the view sets enabled)
        opacity: enabled ? 1 : Theme.disabledOpacity

        Accessible.role: Accessible.Button
        Accessible.name: name

        HoverFill {
            radius: button.radius
            color: tap.pressed ? Theme.pressShade : Theme.lift
            shown: hover.hovered || tap.pressed
        }

        HoverHandler {
            id: hover
        }

        TapHandler {
            id: tap

            gesturePolicy: TapHandler.WithinBounds
            onTapped: button.clicked()
        }

        // The same box for every icon, so play/pause doesn't shift
        Icon {
            anchors.centerIn: parent
            width: Theme.iconMedium
            height: Theme.iconMedium
            path: button.icon
            color: button.primary ? Theme.inkOnAccent : hover.hovered ? Theme.ink : Theme.inkDim
        }
    }

    RowLayout {
        id: card

        Layout.fillWidth: true
        spacing: Theme.gapLarge

        // Cover art; the plain tile with a music note while there is none or
        // it is still loading
        ClippingRectangle {
            implicitWidth: Theme.coverSize
            implicitHeight: Theme.coverSize
            radius: Theme.pictureRadius
            color: Theme.hover

            // The window comes up and the island closes, its keyboard
            // focus going to that window, not back where it came from
            TapHandler {
                enabled: root.can.raise
                onTapped: {
                    Media.raise();
                    Focus.focusReturn = "";
                    IslandState.close();
                }
            }

            Icon {
                anchors.centerIn: parent
                visible: !art.visible
                path: Icons.music
                color: Theme.inkMuted
            }

            Image {
                id: art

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
            Layout.alignment: Qt.AlignVCenter
            spacing: Theme.gapTight

            ScrollingLabel {
                id: title

                Layout.fillWidth: true
                text: root.player ? root.player.trackTitle : "Nothing playing"
                font.pixelSize: Theme.titleFontSize
                font.weight: root.player ? Font.Medium : Font.Normal

                HoverHandler {
                    id: titleHover
                }

                // Cut short where it can't scroll: the whole title in the
                // caption slot
                CaptionSource {
                    hovered: titleHover.hovered && title.truncated && !Theme.textScroll
                    name: title.text
                }
            }

            Label {
                Layout.fillWidth: true
                visible: text !== ""
                text: root.player ? [root.player.trackArtist, root.player.trackAlbum].filter(t => t).join(" · ") : ""
                color: Theme.inkDim
                font.pixelSize: Theme.smallFontSize
            }

            SeekBar {
                id: seekBar

                Layout.fillWidth: true
                Layout.topMargin: Theme.gap
                visible: root.timed
                value: root.timed ? root.elapsed / root.length : 0
                seekable: root.can.seek
                bubbleText: pointerValue >= 0 ? root.clock(pointerValue * root.length) : ""
                onSeeked: value => Media.seek(value * root.length)
            }

            // Elapsed (while dragging, where the drag would land) and total
            RowLayout {
                Layout.fillWidth: true
                visible: root.timed

                Label {
                    Layout.fillWidth: true
                    text: root.clock(seekBar.dragging ? seekBar.shown * root.length : root.elapsed)
                    color: Theme.inkMuted
                    tabular: true
                    font.pixelSize: Theme.tinyFontSize
                }

                Label {
                    text: root.clock(root.length)
                    color: Theme.inkMuted
                    tabular: true
                    font.pixelSize: Theme.tinyFontSize
                }
            }

            // No length, or a stream at its length: a LIVE tag in place of the bar
            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: Theme.gap
                visible: root.player !== null && !root.timed
                spacing: Theme.gap

                // Red with white capitals, sized and centred on the letters'
                // ink (tightBoundingRect), not on the line box: capitals
                // have no descenders and letter spacing trails the last one
                Rectangle {
                    implicitWidth: Math.ceil(liveInk.tightBoundingRect.width) + 2 * Theme.liveTagPadding
                    implicitHeight: Math.ceil(liveInk.tightBoundingRect.height) + 2 * Theme.liveTagPaddingY
                    radius: Theme.liveTagRadius
                    color: Theme.badFill

                    TextMetrics {
                        id: liveInk

                        font: live.font
                        text: live.text
                    }

                    Label {
                        id: live

                        x: Theme.liveTagPadding - liveInk.tightBoundingRect.x
                        // The baseline sits the capitals' height below the
                        // top padding
                        y: Theme.liveTagPaddingY - liveInk.tightBoundingRect.y - baselineOffset
                        text: "LIVE"
                        color: "#ffffff"
                        font.pixelSize: Theme.tinyFontSize
                        font.weight: Font.Bold
                        font.letterSpacing: 0.08 * Theme.tinyFontSize
                    }
                }
            }
        }
    }

    RowLayout {
        id: footer

        Layout.fillWidth: true
        visible: root.player !== null
        spacing: Theme.gap

        // One player: its name
        Label {
            Layout.fillWidth: true
            visible: Media.players.length === 1
            text: root.player ? root.player.identity : ""
            color: Theme.inkDim
            font.pixelSize: Theme.smallFontSize
        }

        // Several: the chips, and "+n" for the rest
        Item {
            Layout.fillWidth: true
            implicitHeight: chips.implicitHeight
            visible: Media.players.length > 1
            clip: true

            Row {
                id: chips

                spacing: Theme.gap

                Repeater {
                    // A ScriptModel keeps the players themselves (a plain
                    // array hands the gallery's objects over as copies)
                    model: ScriptModel {
                        values: root.split.chips
                    }

                    Chip {
                        required property var modelData

                        text: modelData.identity
                        active: modelData === root.player
                        dot: Players.background(modelData, root.player)
                        onClicked: Media.select(modelData)
                    }
                }

                Chip {
                    visible: root.split.more.length > 0
                    text: "+" + root.split.more.length
                    active: root.moreOpen
                    dot: root.split.more.some(p => Players.background(p, root.player))
                    onClicked: root.moreOpen = !root.moreOpen
                }
            }
        }

        Transport {
            enabled: root.can.previous
            icon: Icons.skipBack
            name: "Previous"
            onClicked: Media.previous()
        }

        Transport {
            icon: root.player?.isPlaying ? Icons.pause : Icons.play
            name: root.player?.isPlaying ? "Pause" : "Play"
            primary: true
            enabled: root.can.toggle
            onClicked: Media.togglePlaying()
        }

        Transport {
            enabled: root.can.next
            icon: Icons.skipForward
            name: "Next"
            onClicked: Media.next()
        }
    }

    // The label right over its list (no panel gap between them)
    ColumnLayout {
        Layout.fillWidth: true
        visible: root.showMore
        spacing: 0

        Section {
            id: playersLabel

            title: "Players"
        }

        ListView {
            id: moreList

            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(contentHeight, root.listRoom)
            clip: true
            spacing: Theme.rowGap
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height

            model: ScriptModel {
                values: root.showMore ? root.split.more : []
            }

            ScrollFade {
                flick: moreList
            }

            delegate: ItemRow {
                required property var modelData

                width: moreList.width
                title: modelData.identity
                detail: Players.detail(modelData, Media.stopped(modelData))
                onClicked: {
                    Media.select(modelData);
                    root.moreOpen = false;
                }
            }
        }
    }
}
