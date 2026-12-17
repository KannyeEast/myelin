pragma Singleton

import QtQuick
import Quickshell

import qs.services

import "Oklab.js" as Oklab

// Look and motion. Colours, fonts and the look's variants come from
// Settings (palette, fonts, theme, island.separator; IslandShape switches
// the shadow on and off with island.shadow) and, with theme.source "gnome",
// from GNOME's style and accent (GnomeTheme); sizes
// and motion from the design ("Tokens", "Anatomy"). Sizes come in three kinds: font units (multiples of `unit`,
// the font size: everything that holds text), logical px (radii, gaps,
// borders, insets; radii times island.radius) and fractions of the output
// (limits, never sizes). island.scale multiplies the first two (px()).
//
// Views and controls take every size from here, never a literal; 1 px
// lines (borders, hairlines, dividers) stay 1 px at any scale.
Singleton {
    // Colours: roles, the only colour names the views use (the design's
    // "Colour roles"; README "Colour roles" has the table). Two colour sets
    // (theme.source): "gnome", libadwaita's own colours in GNOME's light or
    // dark style with GNOME's accent, and "palette", mapped by hand from the
    // settings palette (a theme generator will compute them with contrast
    // floors later). No role name starts with "on": QML reads a property
    // on<Name> beside a property <name> as a signal handler and it silently
    // stays black.
    readonly property bool gnome: Settings.theme.source === "gnome"
    // GNOME's light style: theme.mode, else GNOME's color-scheme in GNOME's
    // meaning ("default" and "prefer-light" are light; "prefer-dark" and
    // unset, a box that never ran GNOME, are dark). The palette set has no
    // light variant (theme.mode has no effect there).
    readonly property bool gnomeLight: GnomeTheme.colorScheme === "default" || GnomeTheme.colorScheme === "prefer-light"
    readonly property bool light: gnome && (Settings.theme.mode === "auto" ? gnomeLight : Settings.theme.mode === "light")
    // GNOME's accent colours (accent_bg_color, libadwaita 1.10); an unset or
    // unknown accent-color is blue
    readonly property var gnomeAccents: ({
            "blue": "#3584e4",
            "teal": "#2190a4",
            "green": "#3a944a",
            "yellow": "#c88800",
            "orange": "#ed5b00",
            "red": "#e62d42",
            "pink": "#d56199",
            "purple": "#9141ac",
            "slate": "#6f8396"
        })
    // libadwaita 1.10's colours for each style: the header bar (also the
    // dark sidebar) for the surface; for the sunken ground the secondary
    // sidebar's backdrop (dark) and the secondary sidebar (light), one small
    // step below the surface; the text colour for ink, inkDim and inkMuted:
    // white at 100 %, 72 % (the design's dim text) and 55 % (libadwaita's
    // dim labels) in the dark style, RGB 0 0 6 at 80 % (libadwaita's text),
    // 67 % and 55 % in the light one (the least that keep 7:1 and 4.5:1 on
    // both grounds, as the dark ones do); the status colours' fills
    // (success, warning, error), from which good, warn and bad are made like
    // the accent's ink.
    readonly property var adwaita: light ? {
        surface: "#ffffff",
        ground: "#f3f3f5",
        text: Qt.rgba(0, 0, 6 / 255, 1),
        ink: 0.8,
        inkDim: 0.67,
        inkMuted: 0.55,
        success: "#2ec27e",
        warning: "#e5a50a",
        error: "#e01b24"
    } : {
        surface: "#2e2e32",
        ground: "#252529",
        text: Qt.rgba(1, 1, 1, 1),
        ink: 1,
        inkDim: 0.72,
        inkMuted: 0.55,
        success: "#26a269",
        warning: "#cd9309",
        error: "#c01c28"
    }

    // A colour as libadwaita makes it stand alone on its style's background
    // (text, icons, lines: accent_color, success_color, ...): its OKLab
    // lightness at least 0.85 on dark, at most 0.5 on light (Oklab.js)
    function standalone(c: color, dark: bool): color {
        const s = Oklab.standalone(c.r, c.g, c.b, dark);
        return Qt.rgba(s[0], s[1], s[2], c.a);
    }

    // Grounds: the bar, peeks and dock; panels and the rest notch; the
    // opaque ones for the lock screen
    readonly property color surfaceSolid: gnome ? adwaita.surface : Settings.palette.surface
    readonly property color ground: gnome ? adwaita.ground : Settings.palette.background
    readonly property color surface: Qt.alpha(surfaceSolid, Settings.islandOpacity)
    readonly property color sunken: Qt.alpha(ground, Settings.islandOpacity - 0.01)
    // A selected row (also a raised segment); a hovered row or dock icon
    readonly property color selection: gnome ? Qt.alpha(adwaita.text, 0.12) : Settings.palette.selection
    readonly property color hover: gnome ? Qt.alpha(adwaita.text, 0.06) : Qt.alpha(Settings.palette.selection, 0.5)
    // An open row's card: its details or form under it, the row on top in
    // the selection fill
    readonly property color openRow: gnome ? Qt.alpha(adwaita.text, 0.10) : Qt.alpha(Settings.palette.selection, 0.8)
    // Outlines; the lock screen's idle ring (opaque: libadwaita's border
    // strength, 15 %, over the surface)
    readonly property color border: gnome ? Qt.alpha(adwaita.text, 0.09) : Qt.alpha(Settings.palette.muted, 0.6)
    readonly property color borderSolid: gnome ? Qt.tint(surfaceSolid, Qt.alpha(adwaita.text, 0.15)) : Settings.palette.muted
    // Text and icons (the design's onSurface, onSurfaceDim, onSurfaceMuted):
    // names and values that matter; secondary values and icons; hints and
    // labels. With "palette" inkMuted is the text colour at 70 %, against the
    // design's rule (no alpha text: it fails contrast on light themes); the
    // generator replaces it with a colour of its own.
    readonly property color ink: gnome ? Qt.alpha(adwaita.text, adwaita.ink) : Settings.palette.textBright
    readonly property color inkDim: gnome ? Qt.alpha(adwaita.text, adwaita.inkDim) : Settings.palette.text
    readonly property color inkMuted: gnome ? Qt.alpha(adwaita.text, adwaita.inkMuted) : Qt.alpha(Settings.palette.text, 0.70)
    // The accent as a fill: a switch that is on, a slider's or a progress
    // bar's filled part, a primary button, a count badge, the active
    // workspace's pill (anything with inkOnAccent on it, too)
    readonly property color accent: gnome ? (gnomeAccents[GnomeTheme.accentColor] ?? gnomeAccents.blue) : Settings.palette.accent
    // The accent alone on a surface: text, glyphs, lines and dots in the
    // accent colour (GNOME's standalone accent_color, which stays readable
    // on the style's background; the palette's accent with "palette")
    readonly property color accentInk: gnome ? standalone(accent, !light) : Settings.palette.accent
    // Text and icons on an accent fill (the design's onAccent)
    readonly property color inkOnAccent: gnome ? "#ffffff" : Settings.palette.background
    // A switch's knob, on the accent fill or the bare track: white on both
    // GNOME styles (libadwaita's), the ink with the palette
    readonly property color knob: gnome ? "#ffffff" : ink
    // A lit icon button or chip
    readonly property color accentSoft: Qt.alpha(accent, 0.16)
    // A lit tile (the power panel's Awake while on), under accentInk
    readonly property color accentLit: Qt.alpha(accent, 0.28)
    // Status: charging or connected; a warning; something down or failed
    // (GNOME: the standalone success, warning and error colours)
    readonly property color good: gnome ? standalone(adwaita.success, !light) : Settings.palette.green
    readonly property color warn: gnome ? standalone(adwaita.warning, !light) : Settings.palette.yellow
    readonly property color bad: gnome ? standalone(adwaita.error, !light) : Settings.palette.urgent
    // The red as a fill under white text (the media panel's LIVE tag):
    // libadwaita's error fill, not the lighter colour for text
    readonly property color badFill: gnome ? adwaita.error : Settings.palette.urgent
    // Overlays are ink at a fixed alpha, so they turn from white to black on
    // a light palette by themselves: buttons and chips, slider tracks (and
    // a power tile's hold ring), separators, idle workspace dots; a
    // stepper's − and + (stronger)
    readonly property color fill: Qt.alpha(ink, 0.07)
    readonly property color fillStrong: Qt.alpha(ink, 0.15)
    readonly property color fillSubtle: Qt.alpha(ink, 0.05)
    readonly property color track: Qt.alpha(ink, 0.10)
    readonly property color divider: Qt.alpha(ink, 0.12)
    readonly property color hairline: Qt.alpha(ink, 0.08)
    readonly property color dotIdle: Qt.alpha(ink, 0.36)
    // The line between the bar and the dock (island.separator): the
    // hairline; the groove's dark line and the lighter one under it (on
    // GNOME's light style a soft shade and a white line, so it stays a groove)
    readonly property color separatorHairline: Qt.alpha(ink, 0.14)
    readonly property color grooveDark: light ? Qt.rgba(0, 0, 0, 0.15) : Qt.rgba(0, 0, 0, 0.5)
    readonly property color grooveLight: light ? Qt.rgba(1, 1, 1, 0.9) : Qt.alpha(ink, 0.07)
    // island.separator with "auto" resolved: the groove on a dark surface,
    // the hairline on a light one (lighter than its ink)
    readonly property string separator: Settings.islandSeparator !== "auto" ? Settings.islandSeparator : surfaceSolid.hslLightness > ink.hslLightness ? "hairline" : "groove"
    // Controls (shell/controls/): the border of a segmented control's
    // track; a hovered button (lighter) and a held one (one step darker, on
    // both styles); a danger button's fill and border
    readonly property color fillBorder: Qt.alpha(ink, 0.06)
    readonly property color lift: Qt.alpha(ink, 0.06)
    readonly property color pressShade: Qt.rgba(0, 0, 0, 0.15)
    readonly property color badSoft: Qt.alpha(bad, 0.12)
    readonly property color badBorder: Qt.alpha(bad, 0.30)

    // The families and the size from the settings (fonts.ui, fonts.mono,
    // fonts.size). `font` is the island's text; `monoFont` only code,
    // commands and keys (Label's `mono`). Then the sizes of body text,
    // secondary text, small labels and key hints.
    readonly property string font: Settings.fonts.ui
    readonly property string monoFont: Settings.fonts.mono
    // The font features of a number that changes (Label's `tabular`, and
    // the metrics that measure one): tabular digits, all as wide as "0"
    readonly property var tabularDigits: ({
            "tnum": 1
        })
    readonly property int fontSize: px(unit)
    readonly property int smallFontSize: px(unit - 1)
    readonly property int tinyFontSize: px(unit - 2)
    // A title over a line of detail (the media panel's track, a panel's status)
    readonly property int titleFontSize: px(unit + 1)
    // A count on a dock icon's badge
    readonly property int badgeFontSize: px(7)
    // A pairing code in a panel (the design's 22 at unit 12), in the mono
    // font, its letters spaced by 0.3 of the size
    readonly property int codeFontSize: px(unit * 22 / 12)
    readonly property real codeSpacing: Math.round(0.3 * codeFontSize)
    // The font unit: sizes that hold text are multiples of it (design
    // "Units"); the design's numbers are at 12. Before island.scale: a size
    // of k units is px(k * unit).
    readonly property int unit: Settings.fonts.size
    // Section labels (theme.labels): sentence-case bold headings, or small
    // upper-case letter-spaced labels with "caps"
    readonly property bool capsLabels: Settings.theme.labels === "caps"

    // island.radius: every corner radius of the island is its px value times this
    readonly property real radiusScale: Settings.islandRadius

    // island.scale: every size of the island is its design value times this,
    // on top of the output's own scale (the default 1.15 gives Adwaita's
    // 39 px rows and 14 px text). px() is the one place it applies (but for
    // the synth's dot radius): a size written here as a number (or k units)
    // goes through it once, rounded to whole px; a size made of other sizes
    // (lipClearance, traySpacing, surfaceHeight, ...) never does, or it would
    // be scaled twice. Not scaled: the fractions of the output (barMaxWidth,
    // panelMaxHeight, peekMaxWidth), and, kept as built, the side monitors'
    // notch and the rest notch (its edge fillets do scale: peeks share
    // them, see edgeFillet).
    readonly property real sizeScale: Settings.islandScale
    function px(n: real): int {
        return Math.round(n * sizeScale);
    }

    // The island's output in logical px; Island.qml sets it from its screen,
    // the gallery from its fixture screen. 0 (no screen yet): 1920 x 1080.
    property int outputWidth: 0
    property int outputHeight: 0
    readonly property int screenWidth: outputWidth > 0 ? outputWidth : 1920
    readonly property int screenHeight: outputHeight > 0 ? outputHeight : 1080

    // Layer surface: as wide as the output, as tall as the largest state
    // (bar, dock, the tallest panel and its frame) plus room for the shadow;
    // transparent around the island
    readonly property int shadowMargin: px(48)
    readonly property int surfaceHeight: floatGap + barHeight + dockHeight + 2 * dockMargin + panelMaxHeight + frameInset + shadowMargin
    // The island's one shadow (island.shadow): this far down, blurred this
    // much, this dark, and a thin dark outline around the shape. The set
    // follows the colour set (theme.source): Adwaita's popover shadow with
    // "gnome" (0 4 14, black 45 %, a 1 px outline in black 35 %), the
    // classic one with "palette" (0 8 18, black 55 %, no outline).
    readonly property int shadowOffset: px(gnome ? 4 : 8)
    readonly property int shadowBlur: px(gnome ? 14 : 18)
    readonly property color shadow: Qt.rgba(0, 0, 0, gnome ? 0.45 : 0.55)
    readonly property color shadowOutline: gnome ? Qt.rgba(0, 0, 0, 0.35) : "transparent"

    // Rest: a thin notch at the top edge. Reserves no space, so it hovers over
    // whatever reaches past niri's gap. Without workspaces it is an empty
    // notch this wide. Not scaled (island.scale).
    readonly property int restHeight: 16
    readonly property int restRadius: Math.round(8 * radiusScale)
    readonly property int restPadding: 12
    readonly property int restDotSize: 5
    // The active workspace: a 16 x 5 accent pill
    readonly property int restDotActiveWidth: 16
    readonly property int restDotSpacing: 7
    readonly property int restEmptyWidth: 40

    // Side monitors: a smaller, muted notch (not scaled): the ground and
    // the active dot in ink, both at 85 %
    readonly property color sideBackground: Qt.alpha(ground, 0.85)
    readonly property color sideDotActive: Qt.alpha(ink, 0.85)
    readonly property int sideHeight: 12
    readonly property int sideRadius: 6
    readonly property int sidePadding: 8
    readonly property int sideDotSize: 4
    readonly property int sideDotSpacing: 4
    // The dot under the pointer grows by this
    readonly property real sideDotHoverScale: 1.5

    // Floating states hang this far below the top edge
    readonly property int floatGap: px(8)
    readonly property int barHeight: px(3 * unit)
    readonly property int barRadius: px(12 * radiusScale)
    // Wide enough that the narrowest panel leaves the bar's bottom corners and
    // the lip's shoulders their full curve (owner 2026-12-12: one size, no
    // widening when a panel opens): 520 (design) or 480 + 2 x (12 + 16)
    readonly property int lipClearance: 2 * (barRadius + lipShoulderWidth)
    readonly property int barMinWidth: Math.max(px(520), panelMinWidth + lipClearance)
    // The bar's limit, 60 % of the output (never below barMinWidth): the
    // part that folds (the tray) folds its icons into a +n chip before the
    // bar gets there. Only that part folds; other parts too wide for it
    // still widen the bar.
    readonly property int barMaxWidth: Math.max(barMinWidth, Math.round(0.6 * screenWidth))
    readonly property int barPadding: px(16)
    readonly property int barGroupGap: px(12)
    // The spacing of the bar's left zone (the dots) and its right zone
    readonly property int barLeftSpacing: px(14)
    readonly property int barRightSpacing: px(10)
    // The bar's workspace dots: size, spacing, the active one's pill
    readonly property int barDotSize: px(5)
    readonly property int barDotSpacing: px(5)
    readonly property int barDotActiveWidth: px(16)
    // A tray icon, and the spacing between tray icons (the right zone's)
    readonly property int trayIconSize: px(16)
    readonly property int traySpacing: barRightSpacing
    // The dot under a tray icon (or the +n chip) that asks for attention
    readonly property int attentionDot: 2 * px(2)
    // A Pill (the +n chip): its height and the room either side of its text
    readonly property int pillHeight: px(18)
    readonly property int pillPadding: px(6)
    // The line between a status part (the battery) and its neighbours
    readonly property int statusDividerHeight: px(14)
    // How far around a small target (a tray icon, the layout name, a
    // slider's track) a pointer still counts; around a workspace dot
    readonly property int hitMargin: px(4)
    readonly property int dotHitMargin: px(6)
    // The synth's dots (Synth): columns this far apart, rows this far
    // apart, the lowest row this far above the bar's bottom edge, a dot's
    // radius (the one size not rounded to whole px: the canvas draws
    // fractions), the mask's ramp
    readonly property int synthColumnGap: px(5)
    readonly property int synthRowGap: px(4)
    readonly property int synthInset: px(6)
    readonly property real synthDotRadius: 1.1 * sizeScale
    readonly property int synthRamp: px(36)

    // Peek: one compact row for one event (volume, brightness, keyboard
    // light, a status change; the wide ones: a notification, the summary, a
    // pairing request); never wider than 40 % of the output
    readonly property int peekMaxWidth: Math.round(0.4 * screenWidth)
    // Owner 2026-12-12: smaller than the design's 25u x 3u (it read bigger
    // than the island): 22u x 2.5u, a third lower than the bar
    readonly property int peekWidth: Math.min(px(22 * unit), peekMaxWidth)
    readonly property int peekHeight: px(2.5 * unit)
    readonly property int peekRadius: px(13 * radiusScale)
    readonly property int peekPadding: px(14)
    // A notification's peek: two lines (app and summary, then the body)
    // The same ratio smaller than the design's 32u x 4.2u
    readonly property int notificationPeekWidth: Math.min(px(28.3 * unit), peekMaxWidth)
    readonly property int notificationPeekHeight: px(3.7 * unit)
    readonly property int notificationPeekRadius: px(16 * radiusScale)
    readonly property int notificationPeekPadding: px(12)
    // A notification peek's lead (its picture, app icon or glyph), the
    // picture's corners, and its progress bar's width
    readonly property int peekIconSize: px(24)
    readonly property int peekPictureRadius: px(6 * radiusScale)
    readonly property int peekProgressWidth: px(56)
    // Where a peek or the rest notch meets the top edge: concave fillets
    // (IslandShape); they shrink to nothing as the bar floats down. Scaled
    // with the peeks that hang from them (one value, so nothing jumps when
    // a peek grows out of the rest notch).
    readonly property int edgeFillet: px(10)

    // The bar's centre zone (the clock) is at least this wide
    readonly property int clockWidth: px(210)

    // Compact until a panel opens, then as wide as the panel. An item is a
    // dock icon's hit target and hover disc; items in a section are
    // dockIconSpacing apart, sections dockGroupGap either side of a 1 px
    // divider dockDividerHeight high.
    readonly property int dockItemSize: px(1.85 * unit)
    readonly property int dockHeight: dockItemSize + px(4)
    // Above and below the dock inside its lip
    readonly property int dockMargin: px(2)
    readonly property int dockPadding: px(16)
    readonly property int dockIconSize: px(13)
    readonly property int dockIconSpacing: px(3)
    readonly property int dockGroupGap: px(5)
    readonly property int dockDividerHeight: px(10)
    // A count badge at a dock icon's top right: its height (and least
    // width); it sticks out gap right of the glyph and gapSmall above it
    readonly property int badgeSize: px(10)

    // The island's outline (IslandShape): the dock is a lip of the bar
    // with soft shoulders and rounded bottom corners; an open panel sits in
    // a sunken frame inset in it, which rises into a tab around the open
    // panel's dock icon
    readonly property int lipShoulderWidth: px(16)
    readonly property int lipShoulderHeight: px(10)
    readonly property int lipRadius: px(14 * radiusScale)
    readonly property int frameInset: px(6)
    readonly property int frameRadius: px(9 * radiusScale)
    readonly property int framePadding: px(10)
    readonly property int tabWidth: px(28)
    readonly property int tabRadius: px(7 * radiusScale)
    readonly property int tabFillet: px(6)
    // The line between bar and dock stops this far from the lip's sides
    readonly property int separatorInset: px(10)

    // Panels open in the frame of the dock's lip, which is 0.9 of the bar
    // wide, between panelMinWidth and panelMaxWidth, never wider than the bar
    readonly property real panelWidthRatio: 0.9
    readonly property int panelMinWidth: px(40 * unit)
    readonly property int panelMaxWidth: px(50 * unit)
    readonly property int panelRadius: px(9 * radiusScale)
    readonly property int panelPadding: framePadding
    // Between the blocks of a panel (PanelView's column)
    readonly property int panelGap: px(10)

    // Rows (shell/patterns/ItemRow): one line, two lines; the padding
    // left and right, also the gap between lead, text and actions; the gap
    // between rows in a list. A row's lead (an app icon) is rowIconSize,
    // with rowInset above and below it, so a row with an icon is one line
    // high; a taller lead (a picture) makes the row taller by as much.
    readonly property int rowHeight: px(2.85 * unit)
    readonly property int rowHeightTall: px(3.85 * unit)
    readonly property int rowIconSize: px(20)
    readonly property int rowInset: Math.floor((rowHeight - rowIconSize) / 2)
    // A row's detail (the launcher's generic name) shrinks before the title
    // does, down to this share of the row
    readonly property real rowDetailShare: 0.4
    // A level row's title beside its slider (LevelRow's titleInline): its
    // share of the room the icon, a mute button and the value leave, so the
    // sliders of a list start at one edge
    readonly property real levelTitleShare: 0.35
    readonly property int rowRadius: px(10 * radiusScale)
    // An open row's card (the row and what opened under it)
    readonly property int openRowRadius: px(12 * radiusScale)
    readonly property int rowPadding: px(10)
    readonly property int rowGap: px(2)
    // A row with a lead slot (ItemRow's leadSlot: the clipboard's kinds): the
    // slot's width (rowIconSize high) and the row's padding left of it
    readonly property int rowSlotWidth: px(32)
    readonly property int rowSlotInset: px(2)
    // An expanded row (ItemRow's expanded): the title wraps to this many
    // lines at wrapLineHeight times the font's line height, with this inset
    // above and below
    readonly property int rowExpandedLines: 3
    readonly property int rowExpandedInset: px(8)
    readonly property real wrapLineHeight: 1.5
    // A line of a key help (patterns/KeyHelp)
    readonly property int keyRowHeight: px(2 * unit)
    // A section label: the gap above it and under it
    readonly property int sectionGapAbove: px(12)
    readonly property int sectionGapBelow: px(6)
    // The fade at a scrolled list's cut edge
    readonly property int scrollFade: px(16)
    // A list the keys move through keeps this many rows (its usual row's
    // height each, not px) in view past the selected one, above and below
    // (lib/Reveal); in px for a list of one-line rows
    readonly property real scrollAhead: 1.5
    readonly property real scrollAheadOneLine: scrollAhead * (rowHeight + rowGap)
    // The notifications view: an app's card (its corners, the padding
    // inside it, the gap between two cards; filled with fillSubtle), the
    // corners of its header's hover fill and its entries' selection inside
    // it, its header's height (an icon button with the card's padding above,
    // below and at its right, inside the header's hover fill); the muted
    // apps' row (its height, this far under the history, a hairline over
    // it) and the rows it opens; the empty history's height
    readonly property int groupRadius: px(12 * radiusScale)
    readonly property int groupPadding: px(4)
    readonly property int groupGap: px(6)
    readonly property int groupInnerRadius: Math.max(0, groupRadius - groupPadding)
    readonly property int groupHeaderHeight: iconButtonSize + 2 * groupPadding
    readonly property int mutedHeaderHeight: px(24)
    readonly property int mutedGap: px(10)
    readonly property int mutedRowHeight: px(30)
    readonly property int emptyHeight: px(84)
    // A notification's body lines in the view, in px (Text.FixedHeight):
    // 1.3 times the font's px size (the design's CSS has 1.45; tighter, as
    // its rows read too big). Qt's proportional lineHeight would multiply
    // the font's own line height (about 1.2 times its px size) instead.
    readonly property int bodyLineHeight: Math.round(1.3 * smallFontSize)

    // Gaps inside a view, smallest first: lines of a text block, segments
    // side by side (and the power panel's profiles from its sides); a number
    // by its icon, items of a list; small things in a row (tags, buttons, a
    // glyph and its label, a notification's top and bottom, tiles side by
    // side); the lines of a form; media controls; the cover and its text
    readonly property int gapTight: px(2)
    readonly property int gapSmall: px(4)
    readonly property int gap: px(6)
    readonly property int gapMedium: px(8)
    readonly property int gapLarge: px(12)
    readonly property int gapWide: px(14)

    // Icons (Icon's default size); a small one (in an icon button or a
    // segment, a chevron); a medium one (a field's glyph, a level row's icon,
    // the kind glyph in a row's lead slot: the design's 13 px; an app's icon
    // on a notification group or a muted app's row; the power panel's
    // battery glyph)
    readonly property int iconSize: px(16)
    // Taken from the icon button's box so they always share its parity and
    // sit centred on whole pixels (12 and 14 at scale 1)
    readonly property int iconSmall: iconButtonSize - 2 * px(5)
    readonly property int iconMedium: iconButtonSize - 2 * px(4)
    // A notification's picture in the notifications view (its corners
    // peekPictureRadius); a launcher row's app icon is rowIconSize
    readonly property int notificationPictureSize: px(26)
    // A status dot (a row's state, e.g. a service's); the smaller one (a list's
    // current item, a chip's background-player dot)
    readonly property int statusDot: px(7)
    readonly property int statusDotSmall: px(6)
    // The dot before a row's title that marks it (ItemRow.mark: a changed
    // setting)
    readonly property int markSize: px(5)
    // Pictures: album art; a thumbnail in a row's lead slot (a clipboard
    // image) and its corners; a picture in an expanded row (as high as this,
    // its border included) and its corners; a colour sample in a lead slot
    // and its corners; the wallpaper strip's middle and side frame widths
    // and the gap between them
    readonly property int coverSize: px(72)
    readonly property int thumbWidth: px(32)
    readonly property int thumbHeight: px(22)
    readonly property int thumbRadius: px(4 * radiusScale)
    readonly property int previewHeight: px(96)
    readonly property int previewRadius: px(6 * radiusScale)
    readonly property int swatchSize: px(14)
    readonly property int swatchRadius: px(4 * radiusScale)
    readonly property int wallpaperFrameWidth: px(220)
    readonly property int wallpaperSideWidth: px(96)
    readonly property int wallpaperGap: px(12)
    // A wallpaper frame beside the middle one is dimmed to this
    readonly property real wallpaperSideOpacity: 0.55
    // The border of a selected picture
    readonly property int selectedBorder: px(2)
    // A form's labels (the join form)
    readonly property int formLabelWidth: px(96)

    // Controls (shell/controls/): buttons, icon buttons and segments are
    // this high; a button's corners
    readonly property int controlHeight: px(22)
    readonly property int controlRadius: px(6 * radiusScale)
    // A stepper's value and unit between its − and + (iconButtonSize
    // squares) take at least this much
    readonly property int stepperValueWidth: px(44)
    // A button's room either side, its icon and the gap after it
    readonly property int buttonPadding: px(8)
    readonly property int buttonIconSize: px(11)
    readonly property int buttonIconGap: px(5)
    // A segmented control's track and its raised segment; the track's
    // inset around the segments, a segment's room either side
    readonly property int segmentTrackRadius: px(9 * radiusScale)
    readonly property int segmentRadius: px(7 * radiusScale)
    readonly property int segmentInset: px(3)
    readonly property int segmentPadding: px(10)
    // An action tile (Tile: the power panel's actions): its height (its
    // corners are rowRadius) and its glyph
    readonly property int tileHeight: px(5 * unit)
    readonly property int tileIconSize: px(15)
    // A tile's hold ring (power.confirm "hold"), centred on its glyph: the
    // ring's box and its stroke
    readonly property int holdRingSize: px(30)
    readonly property real holdRingWidth: 2.5 * sizeScale
    // The power panel's battery line: its height and its inset from the
    // panel's sides
    readonly property int batteryLineHeight: px(22)
    readonly property int batteryLineInset: px(6)
    // A switch and its knob
    readonly property int switchWidth: px(34)
    readonly property int switchHeight: px(18)
    // The knob keeps the same whole-pixel gap at the ends and top and bottom
    readonly property int switchKnob: switchHeight - 2 * px(2)
    // A slider (its whole height is the drag target); its mark at 100 %
    readonly property int sliderWidth: px(120)
    readonly property int sliderHeight: px(30)
    readonly property int sliderTickWidth: 1
    readonly property int sliderTickHeight: px(10)
    // A seek bar's height (its pointer target); the line where the pointer
    // is on it
    readonly property int seekHeight: px(14)
    readonly property int seekCursorWidth: px(2)
    // Slider, seek and progress tracks; a track that can't be moved
    readonly property int trackHeight: px(4)
    readonly property int trackHeightThin: px(3)
    readonly property int trackRadius: px(2 * radiusScale)
    // A field drawn with its underline (a search over a list); a boxed
    // field (forms) and its corners
    readonly property int fieldHeight: px(36)
    readonly property int fieldBoxHeight: px(28)
    readonly property int fieldRadius: px(8 * radiusScale)
    // Album art, wallpaper thumbnails
    readonly property int pictureRadius: px(10 * radiusScale)
    readonly property int iconButtonSize: px(22)
    // The media panel's play/pause: an accent disc
    readonly property int playButtonSize: px(34)
    // The media panel's LIVE tag (red, a stream without a length): the room
    // either side of its letters and above and below them, its corners
    readonly property int liveTagPadding: px(5)
    readonly property int liveTagPaddingY: px(3)
    readonly property int liveTagRadius: px(4 * radiusScale)
    // A chip (a value that opens a choice): its height, the room either
    // side, the gap between its icon, text and chevron
    readonly property int chipHeight: px(26)
    readonly property int chipPadding: px(10)
    readonly property int chipGap: px(6)
    // A control's keyboard focus: the ring's width and its gap to the edge
    readonly property int focusRingWidth: px(2)
    readonly property int focusRingGap: px(2)
    // A disabled control
    readonly property real disabledOpacity: 0.4
    // Tallest a panel can be, its padding included: 55 % of the output's height
    readonly property int panelMaxHeight: Math.round(0.55 * screenHeight)

    // Lock screen (shell/lock/), in font units (design v2.1 "Surfaces"):
    // lock.input "field": the clock at rest and, smaller, in the prompt, the
    // date; the avatar and its initial, the gap above it and below it (to
    // the name, and from the name to the field), the field (its width
    // measured from the design, as are the gaps) and the room inside its
    // ends; lock.input "ring": its clock, date and ring
    readonly property int lockClockSize: px(6 * unit)
    readonly property int lockPromptClockSize: px(3.3 * unit)
    readonly property int lockDateSize: px(1.4 * unit)
    readonly property int lockAvatarSize: px(3.7 * unit)
    readonly property int lockInitialSize: px(1.4 * unit)
    readonly property int lockAvatarGap: px(2.5 * unit)
    readonly property int lockNameGap: px(0.5 * unit)
    readonly property int lockFieldHeight: px(3 * unit)
    readonly property int lockFieldWidth: px(20 * unit)
    readonly property int lockFieldPadding: px(unit)
    // The bullets' spacing and the caret's width in the field
    readonly property int lockBulletSpacing: px(2)
    readonly property int lockCaretWidth: 1
    readonly property int lockRingClockSize: px(4 * unit)
    readonly property int lockRingDateSize: px(1.1 * unit)
    readonly property int lockRingSize: px(8 * unit)
    readonly property int lockRingWidth: px(0.7 * unit)
    // Between the clock block, the ring and the line under it
    readonly property int lockGap: px(1.5 * unit)
    // A wrong password shakes the field or the ring this far either way
    readonly property int lockShake: motion === "full" ? px(4) : 0
    // Over the wallpaper with lock.background "wallpaper": black at 50 %,
    // on GNOME's light style the ground at 60 % (its dark text needs a
    // light veil)
    readonly property color lockDim: light ? Qt.alpha(ground, 0.6) : Qt.rgba(0, 0, 0, 0.5)
    // The idle dim's fade to idle.dimOpacity (linear), and its lift on the
    // first input (OutCubic). Neither island.speed nor island.motion changes
    // them: the slow fade is the warning before the lock
    readonly property int idleDimDuration: 1000
    readonly property int idleLiftDuration: 150

    // Motion (design "Motion"), in ms with island.motion and island.speed
    // applied: every duration is divided by the speed; "reduced" makes the
    // shape jump (geometry 0) and drops rise, slide, pulse and scrolling
    // text; "off" drops the fades too. Animations use only these, never a
    // literal.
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
    // "close", "switch", "peek" or "resize"; "swap" (a peek of the same size)
    // takes the resize timing, since the shape doesn't move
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
    readonly property int contentRise: motion === "full" ? px(4) : 0
    // A peek of the same size swapping its content (IslandState.motion
    // "swap"): the old and the new content cross-fade, both at once, in place
    readonly property int crossFadeDuration: fade(110)
    readonly property int contentSlide: motion === "full" ? px(12) : 0
    // The dock fades in with the bar, and out more slowly as it folds away
    readonly property int dockFadeIn: fade(80)
    readonly property int dockFadeOut: fade(120)
    // Small things inside a view: dots, toggles, row highlights, the lit
    // dock icon, a level peek's fill moving on a repeat key
    readonly property int quickDuration: fade(100)
    // A list row coming or going (a display plugged in or out) fades over
    // quickDuration; the rows after it move over rowMove
    readonly property int rowMove: geometry(100)
    // A row lit for a moment to confirm its action (the launcher's result
    // copied) before the island closes
    readonly property int flashDuration: fade(100)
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
    // A line of text too long for its room (ScrollingLabel) scrolls to its
    // end and back, with full motion only (else it is cut short): it waits
    // scrollPause at each end and moves scrollSpeed px a second
    readonly property bool textScroll: motion === "full"
    readonly property int scrollPause: geometry(1500)
    readonly property real scrollSpeed: px(30) * speed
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
    // (also a power tile's Again, power.confirm "twice")
    readonly property int confirmTimeout: 2000
    // A stepper's − or + held down steps again after stepRepeatDelay, then
    // every stepRepeatInterval (no motion: a key-repeat-like rate)
    readonly property int stepRepeatDelay: 400
    readonly property int stepRepeatInterval: 100
    // A power tile held this long runs (power.confirm "hold"). Not scaled by
    // island.speed nor dropped by island.motion: it is a safety catch, not
    // a motion
    readonly property int holdTime: 600
    // The lock screen: the prompt coming up (the clock shrinking and moving
    // up), a wrong password's shake (four legs, two shakes; invented: the
    // design gives no time), the field filling accent once PAM accepted, then
    // everything fading out after the unlock
    readonly property int lockPrompt: geometry(250)
    readonly property int lockPromptEasing: Easing.OutQuart
    readonly property int lockShakeDuration: geometry(320)
    readonly property int lockLeaveFill: fade(150)
    readonly property int lockLeaveFade: fade(200)
}
