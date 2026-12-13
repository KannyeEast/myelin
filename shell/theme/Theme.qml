pragma Singleton

import QtQuick
import Quickshell

import qs.services

// Look and motion. Colours, fonts and the look's variants come from
// Settings (palette, fonts, theme, island.separator; IslandShape switches
// the shadow on and off with island.shadow); sizes
// and motion from design v2 ("Tokens", "Anatomy"). Sizes come in three kinds: font units (multiples of `unit`,
// the font size: everything that holds text), logical px (radii, gaps,
// borders, insets; radii times island.radius) and fractions of the output
// (limits, never sizes).
Singleton {
    // Colours: roles, the only colour names the views use (design v2's
    // "Colour roles"; README "Palette" has the table). Mapped by hand from the
    // settings palette for now; the theme generator (design v2 phase D8)
    // will compute them with contrast floors. No role name starts with "on":
    // QML reads a property on<Name> beside a property <name> as a signal
    // handler and it silently stays black.

    // Grounds: the bar, peeks and dock; panels and the rest notch; the
    // opaque ones for the lock screen
    readonly property color surface: Qt.alpha(Settings.palette.surface, Settings.islandOpacity)
    readonly property color sunken: Qt.alpha(Settings.palette.background, Settings.islandOpacity - 0.01)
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
    // A lit icon button or chip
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
    // The line between the bar and the dock (island.separator): the
    // hairline; the groove's dark line and the lighter one under it
    readonly property color separatorHairline: Qt.alpha(ink, 0.14)
    readonly property color grooveDark: Qt.rgba(0, 0, 0, 0.5)
    readonly property color grooveLight: Qt.alpha(ink, 0.07)
    // island.separator with "auto" resolved: the groove on a dark surface,
    // the hairline on a light one (lighter than its ink)
    readonly property string separator: Settings.islandSeparator !== "auto" ? Settings.islandSeparator : surfaceSolid.hslLightness > ink.hslLightness ? "hairline" : "groove"
    // Controls (shell/controls/): the border of a segmented control's
    // track; a hovered button (lighter) and a held one (one step darker);
    // a danger button's fill and border
    readonly property color fillBorder: Qt.alpha(ink, 0.06)
    readonly property color lift: Qt.alpha(ink, 0.06)
    readonly property color pressShade: Qt.rgba(0, 0, 0, 0.15)
    readonly property color badSoft: Qt.alpha(bad, 0.12)
    readonly property color badBorder: Qt.alpha(bad, 0.30)

    // The families and the size from the settings (fonts.ui, fonts.mono,
    // fonts.size), not fonts.uiSize or fonts.monoSize (other apps' sizes,
    // for a theme export later). `font` is the island's text; `monoFont`
    // only code, commands and keys (Label's `mono`). Then the sizes of body
    // text, secondary text, small labels and key hints.
    readonly property string font: Settings.fonts.ui
    readonly property string monoFont: Settings.fonts.mono
    // The font features of a number that changes (Label's `tabular`, and
    // the metrics that measure one): tabular digits, all as wide as "0"
    readonly property var tabularDigits: ({
            "tnum": 1
        })
    readonly property int fontSize: unit
    readonly property int smallFontSize: unit - 1
    readonly property int tinyFontSize: unit - 2
    // The font unit: sizes that hold text are multiples of it (design v2
    // "Units"); the design's numbers are at 12
    readonly property int unit: Settings.fonts.size
    // Section labels (theme.labels): sentence-case bold headings, or small
    // upper-case letter-spaced labels with "caps"
    readonly property bool capsLabels: Settings.theme.labels === "caps"

    // island.radius: every corner radius of the island is its px value times this
    readonly property real radiusScale: Settings.islandRadius

    // The island's output in logical px; Island.qml sets it from its screen,
    // the gallery from its fixture screen. 0 (no screen yet): 1920 x 1080.
    property int outputWidth: 0
    property int outputHeight: 0
    readonly property int screenWidth: outputWidth > 0 ? outputWidth : 1920
    readonly property int screenHeight: outputHeight > 0 ? outputHeight : 1080

    // Layer surface: as wide as the output, as tall as the largest state
    // (bar, dock, the tallest panel and its frame) plus room for the shadow;
    // transparent around the island
    readonly property int shadowMargin: 48
    readonly property int surfaceHeight: floatGap + barHeight + dockHeight + 2 * dockMargin + panelMaxHeight + frameInset + shadowMargin
    // The island's one shadow (island.shadow): this far down, blurred this
    // much, this dark, and a thin dark outline around the shape. The set
    // follows the colour set (theme.source): Adwaita's popover shadow with
    // "gnome" (0 4 14, black 45 %, a 1 px outline in black 35 %), the
    // classic one with "palette" (0 8 18, black 55 %, no outline).
    readonly property bool gnomeShadow: Settings.theme.source === "gnome"
    readonly property int shadowOffset: gnomeShadow ? 4 : 8
    readonly property int shadowBlur: gnomeShadow ? 14 : 18
    readonly property color shadow: Qt.rgba(0, 0, 0, gnomeShadow ? 0.45 : 0.55)
    readonly property color shadowOutline: gnomeShadow ? Qt.rgba(0, 0, 0, 0.35) : "transparent"

    // Rest: a thin notch at the top edge. Reserves no space, so it hovers over
    // whatever reaches past niri's gap. Without workspaces it is an empty
    // notch this wide.
    readonly property int restHeight: 16
    readonly property int restRadius: Math.round(8 * radiusScale)
    readonly property int restPadding: 12
    readonly property int restDotSize: 5
    // The active workspace: a 16 x 5 accent pill (notch and bar)
    readonly property int dotActiveWidth: 16
    readonly property int restDotSpacing: 7
    readonly property int restEmptyWidth: 40

    // Side monitors: a smaller, muted notch
    readonly property color sideBackground: Qt.alpha(Settings.palette.background, 0.85)
    readonly property color sideDotActive: Qt.alpha(Settings.palette.textBright, 0.85)
    readonly property int sideHeight: 12
    readonly property int sideRadius: 6
    readonly property int sidePadding: 8
    readonly property int sideDotSize: 4

    // Floating states hang this far below the top edge
    readonly property int floatGap: 8
    readonly property int barHeight: 3 * unit
    readonly property int barRadius: Math.round(12 * radiusScale)
    // Wide enough that the narrowest panel leaves the bar's bottom corners and
    // the lip's shoulders their full curve (owner 2026-12-12: one size, no
    // widening when a panel opens): 520 (design) or 480 + 2 x (12 + 16)
    readonly property int lipClearance: 2 * (barRadius + lipShoulderWidth)
    readonly property int barMinWidth: Math.max(520, panelMinWidth + lipClearance)
    // The bar's limit, 60 % of the output (never below barMinWidth): the
    // tray folds its icons into a +n chip before the bar gets there. Only
    // the tray folds; other parts too wide for it still widen the bar.
    readonly property int barMaxWidth: Math.max(barMinWidth, Math.round(0.6 * screenWidth))
    readonly property int barPadding: 16
    readonly property int barGroupGap: 12
    // The spacing of the bar's left zone (the dots) and its right zone
    readonly property int barLeftSpacing: 14
    readonly property int barRightSpacing: 10
    // A tray icon, and the spacing between tray icons (the right zone's)
    readonly property int trayIconSize: 16
    readonly property int traySpacing: barRightSpacing
    // The dot under a tray icon (or the +n chip) that asks for attention
    readonly property int attentionDot: 4
    // The +n chip: its height and the room either side of its text
    readonly property int chipHeight: 18
    readonly property int chipPadding: 6
    // The line between a status part (the battery) and its neighbours
    readonly property int statusDividerHeight: 14

    // Peek: one compact row for one event (volume, brightness, keyboard
    // light, notification); never wider than 40 % of the output
    readonly property int peekMaxWidth: Math.round(0.4 * screenWidth)
    // Owner 2026-12-12: smaller than the design's 25u x 3u (it read bigger
    // than the island): 22u x 2.5u, a third lower than the bar
    readonly property int peekWidth: Math.min(22 * unit, peekMaxWidth)
    readonly property int peekHeight: Math.round(2.5 * unit)
    readonly property int peekRadius: Math.round(13 * radiusScale)
    readonly property int peekPadding: 14
    // A notification's peek: two lines (app and summary, then the body)
    // The same ratio smaller than the design's 32u x 4.2u
    readonly property int notificationPeekWidth: Math.min(Math.round(28.3 * unit), peekMaxWidth)
    readonly property int notificationPeekHeight: Math.round(3.7 * unit)
    readonly property int notificationPeekRadius: Math.round(16 * radiusScale)
    readonly property int notificationPeekPadding: 12
    // Where a peek or the rest notch meets the top edge: concave fillets
    // (IslandShape); they shrink to nothing as the bar floats down
    readonly property int edgeFillet: 10

    // The bar's centre zone (the clock) is at least this wide
    readonly property int clockWidth: 210

    // Compact until a panel opens, then as wide as the panel. An item is a
    // dock icon's hit target and hover disc; items in a section are
    // dockIconSpacing apart, sections dockGroupGap either side of a 1 px
    // divider dockDividerHeight high.
    readonly property int dockItemSize: Math.round(1.85 * unit)
    readonly property int dockHeight: dockItemSize + 4
    // Above and below the dock inside its lip
    readonly property int dockMargin: 2
    readonly property int dockPadding: 16
    readonly property int dockIconSize: 13
    readonly property int dockIconSpacing: 3
    readonly property int dockGroupGap: 5
    readonly property int dockDividerHeight: 10

    // The island's outline (IslandShape): the dock is a lip of the bar
    // with soft shoulders and rounded bottom corners; an open panel sits in
    // a sunken frame inset in it, which rises into a tab around the open
    // panel's dock icon
    readonly property int lipShoulderWidth: 16
    readonly property int lipShoulderHeight: 10
    readonly property int lipRadius: Math.round(14 * radiusScale)
    readonly property int frameInset: 6
    readonly property int frameRadius: Math.round(9 * radiusScale)
    readonly property int framePadding: 10
    readonly property int tabWidth: 28
    readonly property int tabRadius: Math.round(7 * radiusScale)
    readonly property int tabFillet: 6

    // Panels open in the frame of the dock's lip, which is 0.9 of the bar
    // wide, between panelMinWidth and panelMaxWidth, never wider than the bar
    readonly property real panelWidthRatio: 0.9
    readonly property int panelMinWidth: 40 * unit
    readonly property int panelMaxWidth: 50 * unit
    readonly property int panelRadius: Math.round(9 * radiusScale)
    readonly property int panelPadding: framePadding

    // Rows (shell/patterns/ItemRow): one line, two lines; the padding
    // left and right, also the gap between lead, text and actions; the gap
    // between rows in a list
    readonly property int rowHeight: Math.round(2.85 * unit)
    readonly property int rowHeightTall: Math.round(3.85 * unit)
    readonly property int rowRadius: Math.round(10 * radiusScale)
    readonly property int rowPadding: 10
    readonly property int rowGap: 2
    // A section label: the gap above it and under it
    readonly property int sectionGapAbove: 12
    readonly property int sectionGapBelow: 6
    // The fade at a scrolled list's cut edge
    readonly property int scrollFade: 16

    // Controls (shell/controls/): buttons, icon buttons and segments are
    // this high; a button's corners
    readonly property int controlHeight: 22
    readonly property int controlRadius: Math.round(6 * radiusScale)
    // A segmented control's track and its raised segment
    readonly property int segmentTrackRadius: Math.round(9 * radiusScale)
    readonly property int segmentRadius: Math.round(7 * radiusScale)
    // Slider, seek and progress tracks
    readonly property int trackRadius: Math.round(2 * radiusScale)
    // Album art, wallpaper thumbnails
    readonly property int pictureRadius: Math.round(10 * radiusScale)
    readonly property int iconButtonSize: 22
    // A disabled control
    readonly property real disabledOpacity: 0.4
    // Tallest a panel can be, its padding included: 55 % of the output's height
    readonly property int panelMaxHeight: Math.round(0.55 * screenHeight)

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

    // Motion (design v2 "Motion"), in ms with island.motion and island.speed
    // applied: every duration is divided by the speed; "reduced" makes the
    // shape jump (geometry 0) and drops rise, slide and pulse; "off" drops
    // the fades too. Animations use only these, never a literal.
    readonly property string motion: Settings.islandMotion
    readonly property real speed: Settings.islandSpeed

    // A duration of the shape (geometry): only with full motion
    function geometry(ms: int): int {
        return motion === "full" ? Math.round(ms / speed) : 0;
    }
    // A fade, or a small thing (dots, toggles, highlights): not with "off"
    function fade(ms: int): int {
        return motion === "off" ? 0 : Math.round(ms / speed);
    }

    // The shape: opening or growing (rest -> bar or peek, bar -> panel,
    // peek -> panel), closing (anything -> rest, panel -> bar), panel ->
    // panel (height only), a peek in or a peek changing size; and the size
    // following its content (a list filtering, a tray icon coming)
    readonly property int morphOpen: geometry(200)
    readonly property int morphClose: geometry(150)
    readonly property int morphSwitch: geometry(180)
    readonly property int morphPeek: geometry(180)
    readonly property int resizeDuration: geometry(120)
    readonly property int morphEasing: Easing.OutQuart
    readonly property int morphCloseEasing: Easing.OutCubic

    // Duration and curve of one kind of motion (IslandState.motion): "open",
    // "close", "switch", "peek" or "resize"
    function morph(kind: string): int {
        return kind === "open" ? morphOpen : kind === "close" ? morphClose : kind === "switch" ? morphSwitch : kind === "peek" ? morphPeek : resizeDuration;
    }
    function morphCurve(kind: string): int {
        return kind === "close" || kind === "resize" ? morphCloseEasing : morphEasing;
    }

    // Content arrives during the morph: the old view fades out (linear),
    // the new one starts contentDelay after the change and fades in; both
    // move contentRise down into the new shape, or contentSlide sideways on
    // a panel switch, over contentMove
    readonly property int fadeOutDuration: fade(60)
    readonly property int fadeInDuration: fade(110)
    readonly property int contentDelay: fade(60)
    readonly property int contentMove: geometry(180)
    readonly property int contentRise: motion === "full" ? 4 : 0
    readonly property int contentSlide: motion === "full" ? 12 : 0
    // The dock fades in with the bar, and out more slowly as it folds away
    readonly property int dockFadeIn: fade(80)
    readonly property int dockFadeOut: fade(120)
    // Small things inside a view: dots, toggles, row highlights, the lit
    // dock icon
    readonly property int quickDuration: fade(100)
    // The bell badge when something arrives while the island is open
    readonly property int pulseDuration: geometry(240)
    // A hover fill on rows and controls fades in, then out more slowly
    readonly property int hoverIn: fade(100)
    readonly property int hoverOut: fade(160)
    // The caption slot (Caption): the clock and a caption cross-fade, with
    // full motion only (design: reduced is the same without the fade). The
    // waits are hover intent, like island.hover's delays: neither motion nor
    // speed changes them. A caption shows after captionDelay of hover; the
    // clock returns captionReturn after the last hover ended.
    readonly property int captionFade: geometry(100)
    readonly property int captionDelay: 250
    readonly property int captionReturn: 400
    // The bar's synth fades in when audio starts and out once it is silent
    // (it shows with full motion only)
    readonly property int synthFadeIn: fade(400)
    readonly property int synthFadeOut: fade(1200)
    // Scrolling over the dock steps one panel per wheel notch, then drops
    // what comes in for this long, so a fast spin or a touchpad flick
    // doesn't race through the panels
    readonly property int dockScrollGap: 150
    // The same for scrolling over the bar's workspace dots (one workspace
    // per notch)
    readonly property int workspaceScrollGap: dockScrollGap
    // ... and over the bar's keyboard layout (one layout per notch)
    readonly property int layoutScrollGap: dockScrollGap
    // A danger button's second step waits this long for the second click
    readonly property int confirmTimeout: 2000
}
