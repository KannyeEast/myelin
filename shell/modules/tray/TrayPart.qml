pragma ComponentBehavior: Bound

import QtQuick

import qs.island
import qs.island.bar
import qs.lib
import qs.services
import qs.theme
import qs.widgets

// The tray module's part of the bar: the tray icons, traySpacing apart.
// Where it folds (its zone sets `room`; BarView.foldZone: the first tray
// part of the left, centre and right zones), it draws the mic glyph while
// an app records (Bus.micShown), then as many icons as fit in that room
// after the glyph (and at most bar.tray.max), and a +n chip for the others
// that opens the tray list (TrayView, which shows those:
// IslandState.barFoldCount). Any other tray part draws the icons only, all
// of them. The icons stay in one Repeater over Tray.shown (only hidden past
// `count`): a new model would rebuild them and close an open menu.
BarPart {
    id: root

    // The widest the +n chip gets: its text with as many digits as the tray
    // has items (tabular digits: every count with that many digits is as
    // wide)
    readonly property real chipReserve: Math.ceil(chipMetrics.advanceWidth) + 2 * Theme.pillPadding
    // One tray icon and the gap after it
    readonly property real step: Theme.trayIconSize + Theme.traySpacing
    // The room the mic glyph takes from the icons while it shows: one icon
    // step
    readonly property real micStep: Bus.micShown ? step : 0
    // The tray's colour (bar.tray.tint): the accent ink for "accent", inkDim
    // for "mono", ink for "color" (the mic glyph; tray icons keep their own
    // colours then)
    readonly property color tint: Settings.bar.tray.tint === "accent" ? Theme.accentInk : Settings.bar.tray.tint === "mono" ? Theme.inkDim : Theme.ink

    // How many of `total` tray icons fit in `room` px (Theme.trayIconSize,
    // Theme.traySpacing apart), at most `max` (0: no limit). When not all
    // of them can show, the +n chip's room is kept after the ones that do.
    function fitCount(total: int, room: real, max: int): int {
        if (total * step - Theme.traySpacing <= room && (max === 0 || total <= max))
            return total;
        const fit = Math.max(0, Math.floor((room - chipReserve) / step));
        return Math.min(total, fit, max > 0 ? max : total);
    }

    count: room < 0 ? icons.count : Math.min(fitCount(Tray.shown.length, room - micStep, Settings.bar.tray.max), icons.count)
    shown: icons.count > 0 || tray.mic
    implicitWidth: tray.implicitWidth
    implicitHeight: tray.implicitHeight

    TextMetrics {
        id: chipMetrics

        font.family: Theme.font
        font.pixelSize: Theme.tinyFontSize
        font.features: Theme.tabularDigits
        text: "+" + Tray.shown.length
    }

    Row {
        id: tray

        // The mic glyph shows: only where the part folds
        readonly property bool mic: root.room >= 0 && Bus.micShown

        spacing: Theme.traySpacing

        // The microphone in use, in the tray's colour (bar.tray.tint); a
        // click opens Sound (while the sound module is on)
        Icon {
            anchors.verticalCenter: parent.verticalCenter
            visible: tray.mic
            implicitWidth: Theme.trayIconSize
            implicitHeight: Theme.trayIconSize
            path: Icons.mic
            color: root.tint

            HoverHandler {
                id: micHover

                margin: Theme.hitMargin
            }

            TapHandler {
                margin: Theme.hitMargin
                enabled: IslandState.enabled("sound")
                onTapped: IslandState.togglePanel("sound")
            }

            CaptionSource {
                hovered: micHover.hovered
                icon: Icons.mic
                name: "Microphone"
                detail: Format.inUseBy(Bus.micApps)
            }
        }

        Repeater {
            id: icons

            model: Tray.shown

            TrayItem {
                required property var modelData
                required property int index

                item: modelData
                tint: root.tint
                visible: index < root.count
            }
        }

        // The others: opens the tray list; an accent dot under it while
        // one of them asks for attention
        Pill {
            id: chip

            readonly property int more: icons.count - root.count

            anchors.verticalCenter: parent.verticalCenter
            visible: more > 0
            text: "+" + chip.more
            lit: chipHover.hovered

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.bottom
                anchors.topMargin: 1
                visible: Tray.shown.slice(root.count).some(i => Tray.needsAttention(i))
                width: Theme.attentionDot
                height: width
                radius: width / 2
                color: Theme.accentInk
            }

            HoverHandler {
                id: chipHover
            }

            TapHandler {
                onTapped: IslandState.togglePanel("tray")
            }

            CaptionSource {
                hovered: chipHover.hovered
                name: chip.more + " more"
            }
        }
    }
}
