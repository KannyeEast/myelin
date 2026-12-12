pragma Singleton

import QtQuick
import Quickshell

import qs.services

// Look and motion. Colours and the font come from Settings (palette,
// fonts.mono); sizes and motion are starting values from the design draft,
// not settled.
Singleton {
    // Colours: roles, the only colour names the views use (design v2's
    // "Colour roles"; README "Palette" has the table). Mapped by hand from the
    // settings palette for now; the theme generator (design v2 phase D8)
    // will compute them with contrast floors. No role name starts with "on":
    // QML reads a property on<Name> beside a property <name> as a signal
    // handler and it silently stays black.

    // Grounds: the bar, peeks and dock; panels and the rest notch; the
    // opaque ones for the lock screen
    readonly property color surface: Qt.alpha(Settings.palette.surface, 0.97)
    readonly property color sunken: Qt.alpha(Settings.palette.background, 0.96)
    readonly property color ground: Settings.palette.background
    readonly property color surfaceSolid: Settings.palette.surface
    // A selected row; a hovered row or dock icon
    readonly property color selection: Settings.palette.selection
    readonly property color hover: Qt.alpha(Settings.palette.selection, 0.5)
    // Outlines; the lock screen's idle ring
    readonly property color border: Qt.alpha(Settings.palette.muted, 0.6)
    readonly property color borderSolid: Settings.palette.muted
    // Text and icons (the design's onSurface, onSurfaceDim, onSurfaceMuted):
    // names and values that matter; secondary values and icons; hints and
    // labels. inkMuted is the text colour at 70 % for now, against the
    // design's rule (no alpha text: it fails contrast on light themes); the
    // generator replaces it with a colour of its own.
    readonly property color ink: Settings.palette.textBright
    readonly property color inkDim: Settings.palette.text
    readonly property color inkMuted: Qt.alpha(Settings.palette.text, 0.70)
    readonly property color accent: Settings.palette.accent
    // Text and icons on an accent fill (the design's onAccent)
    readonly property color inkOnAccent: Settings.palette.background
    // A lit dock icon or chip
    readonly property color accentSoft: Qt.alpha(Settings.palette.accent, 0.16)
    // Status: charging or connected; a warning; something down or failed
    readonly property color good: Settings.palette.green
    readonly property color warn: Settings.palette.yellow
    readonly property color bad: Settings.palette.urgent
    // Overlays are ink at a fixed alpha, so they turn from white to black on
    // a light palette by themselves: buttons and chips, slider tracks,
    // separators, idle workspace dots
    readonly property color fill: Qt.alpha(ink, 0.07)
    readonly property color fillSubtle: Qt.alpha(ink, 0.05)
    readonly property color track: Qt.alpha(ink, 0.10)
    readonly property color divider: Qt.alpha(ink, 0.12)
    readonly property color hairline: Qt.alpha(ink, 0.08)
    readonly property color dotIdle: Qt.alpha(ink, 0.36)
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

    // The bar's centre zone (the clock) is at least this wide
    readonly property int clockWidth: 210

    // Compact until a panel opens, then as wide as the panel
    readonly property int dockHeight: 30
    readonly property int dockPadding: 16
    readonly property int dockIconSize: 13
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
}
