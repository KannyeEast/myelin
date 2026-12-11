pragma Singleton

import QtQuick
import Quickshell

import qs.services

// Look and motion. Colours and the font come from Settings (palette,
// fonts.mono); sizes and motion are starting values from the design draft,
// not settled.
Singleton {
    // Colours: from the settings palette; the white-alpha neutrals and the
    // shadow are fixed
    readonly property color background: Qt.alpha(Settings.palette.surface, 0.97)
    readonly property color panelBackground: Qt.alpha(Settings.palette.background, 0.96)
    readonly property color border: Qt.alpha(Settings.palette.muted, 0.6)
    readonly property color accent: Settings.palette.accent
    readonly property color accentSoft: Qt.alpha(Settings.palette.accent, 0.14)
    // Text and icons drawn on an accent fill
    readonly property color onAccent: Settings.palette.background
    readonly property color ok: Settings.palette.green
    readonly property color bad: Settings.palette.urgent
    readonly property color text: Settings.palette.textBright
    readonly property color textDim: Settings.palette.text
    readonly property color textMuted: Qt.alpha(Settings.palette.text, 0.55)
    readonly property color divider: Qt.rgba(1, 1, 1, 0.12)
    readonly property color hairline: Qt.rgba(1, 1, 1, 0.08)
    readonly property color rowHover: Qt.alpha(Settings.palette.selection, 0.5)
    readonly property color dotIdle: Qt.rgba(1, 1, 1, 0.22)
    readonly property color shadow: Qt.rgba(0, 0, 0, 0.55)

    // The family from the settings; the sizes are the island's own, not
    // fonts.monoSize (that is the terminal's size, for a theme export later)
    readonly property string font: Settings.fonts.mono
    readonly property int fontSize: 12
    readonly property int smallFontSize: 11
    readonly property int tinyFontSize: 10

    // Layer surface: fixed at the largest state's size, transparent around the island
    readonly property int surfaceWidth: 900
    readonly property int surfaceHeight: 600

    // Rest: a thin notch at the top edge. Reserves no space, so it hovers over
    // whatever reaches past niri's gap.
    readonly property int restHeight: 16
    readonly property int restRadius: 8
    readonly property int restPadding: 12
    readonly property int restDotSize: 5

    // Side monitors: a smaller, muted notch
    readonly property color sideBackground: Qt.alpha(Settings.palette.background, 0.85)
    readonly property color sideDotActive: Qt.alpha(Settings.palette.textBright, 0.85)
    readonly property int sideHeight: 12
    readonly property int sideRadius: 6
    readonly property int sidePadding: 8
    readonly property int sideDotSize: 4

    // Floating states hang this far below the top edge
    readonly property int floatGap: 28
    readonly property int barHeight: 42
    readonly property int barRadius: 14
    readonly property int barMinWidth: 560
    readonly property int barPadding: 18
    readonly property int barGroupGap: 14

    // Peek: one compact row for one event (volume, brightness, keyboard light, notification)
    readonly property int peekWidth: 300
    readonly property int peekHeight: 34
    readonly property int peekRadius: 17
    readonly property int peekPadding: 14
    // A notification's peek: two lines (app and summary, then the body)
    readonly property int notificationPeekWidth: 380
    readonly property int notificationPeekHeight: 46
    readonly property int notificationPeekRadius: 18

    // The clock's part of the bar
    readonly property int clockWidth: 210

    // Compact until a panel opens, then as wide as the panel
    readonly property int dockHeight: 30
    readonly property int dockPadding: 16
    readonly property int dockIconSize: 12
    readonly property int dockIconSpacing: 18

    // Panels drop out from under the bar, narrower than it and tucked behind it
    readonly property real panelWidthRatio: 0.9
    readonly property int panelRadius: 15
    readonly property int panelTuck: 21
    readonly property int panelPadding: 14
    readonly property int rowRadius: 10
    // Tallest a panel can be: what the fixed surface leaves under the bar and the dock
    readonly property int panelMaxHeight: surfaceHeight - floatGap - barHeight - dockHeight

    // Lock screen (shell/lock/): swaylock's ring, the clock above it
    readonly property int lockRingSize: 120
    readonly property int lockRingWidth: 10
    readonly property int lockTextSize: 14
    readonly property int lockClockSize: 64
    readonly property int lockDateSize: 16
    readonly property int lockGap: 24
    // Over the wallpaper with lock.background "wallpaper"
    readonly property color lockDim: Qt.rgba(0, 0, 0, 0.5)
    // The idle dim's fade to idle.dimOpacity
    readonly property int idleDimDuration: 1000

    // Motion
    readonly property int morphDuration: 170
    readonly property int morphEasing: Easing.OutQuart
    readonly property int fadeInDuration: 110
    readonly property int fadeOutDuration: 60
    // Small things inside a view: dots, toggles, row highlights
    readonly property int quickDuration: 100
    readonly property int hoverOpenDelay: 40
    readonly property int hoverCloseDelay: 250
}
