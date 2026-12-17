import QtQuick
import QtQuick.Layouts

import qs.controls
import qs.lib
import qs.theme
import qs.widgets

// A row in a panel list (an app, a network, a device, an entry): `lead` (an
// icon or picture; Theme.rowIconSize keeps the row one line high),
// `title`, `subtitle` (makes it a two-line row; `subtitleColor` inkMuted,
// Theme.bad for a failure), `tag` (small items right
// after the title, e.g. a lock), `detail` (a muted text on the right, e.g.
// an app's generic name), `trailing` (values and marks on the right) and
// `actions` (buttons). The actions show only while the pointer is on the
// row or it is `selected` (with `actionsOnSelect` false only under the
// pointer), and the trailing items give them their place meanwhile; the
// detail stays. When the row is short of room the detail shrinks first
// (eliding), down to Theme.rowDetailShare of the row, then the title elides
// (`titleElide`: at the end, or in the middle for a path). `titleMatches`,
// `subtitleMatches` and `detailMatches` light letters in accentInk: lists of
// [start, end) ranges (matched letters of a search). `leadSlot`: the lead is
// a box of Theme.rowSlotWidth, close to the row's left edge, even when it is
// empty, so every row's text starts at one edge (the items in it centre
// themselves). `expanded`: the title wraps to Theme.rowExpandedLines, the
// `media` component (e.g. a big picture, at its implicit size, no wider than
// the text) is made and shown above the title with the subtitle as its
// caption (inkDim), and once the row is taller than a line the lead and the
// right end move to the top. Hover fill fades in and out; a selected row
// has the selection fill; flash() lights the row for Theme.flashDuration,
// then emits `flashed` (an action confirmed before the island closes). A
// click emits `clicked`, a right or middle click `secondaryClicked` with
// its button; a click on a control in the row is the control's own
// (controls grab the press). `muted` dims the title (a result still
// pending, a port without a cable); `ink` is the colour for a glyph in the lead (accentInk, dimmed
// with the title). `mono` sets the title in the mono font (a command, a
// calculation), `subtitleMono` the subtitle (smaller: a key path). `mark`:
// an accent dot before the title (a changed setting). Disabled: dimmed, no
// clicks.
//
// Named ItemRow, not Row: a view importing qs.patterns would get it in
// place of QtQuick's Row.
Rectangle {
    id: root

    property string title: ""
    property string subtitle: ""
    property color subtitleColor: Theme.inkMuted
    property string detail: ""
    property var titleMatches: []
    property var subtitleMatches: []
    property var detailMatches: []
    property int titleElide: Text.ElideRight
    property bool selected: false
    property bool actionsOnSelect: true
    property bool expanded: false
    property bool leadSlot: false
    property bool muted: false
    property bool mono: false
    property bool subtitleMono: false
    property bool mark: false
    property alias lead: leadBox.data
    // Made only while expanded
    property Component media: null
    property alias tag: tagRow.data
    property alias trailing: trailingRow.data
    property alias actions: actionsRow.data

    readonly property bool hovered: hover.hovered
    // Some action is there to show (RowLayout skips hidden items)
    readonly property bool hasActions: actionsRow.implicitWidth > 0
    readonly property bool showActions: hasActions && (hover.hovered || actionsOnSelect && selected)
    // Left of the lead (or the text); the right end keeps Theme.rowPadding
    readonly property int padStart: leadSlot ? Theme.rowSlotInset : Theme.rowPadding
    // Expanded and more than one line: the title wraps (decided by the
    // widths: lineCount would depend on the line height it sets)
    readonly property bool titleWraps: expanded && Math.ceil(titleLabel.implicitWidth) > titleLabel.width
    // Taller than a line: the lead and the right end move to the top; a row
    // that still fits one line keeps them where an unexpanded row has them
    readonly property bool tall: titleWraps || mediaBox.active
    // The colour of a glyph in the lead (a calculation's =, a command's
    // prompt): the accent, muted with the title
    readonly property color ink: muted ? Theme.inkMuted : Theme.accentInk
    // Lit by flash()
    property bool flashing: false

    // The detail's width: as wide as its text while the title fits, else
    // shrunk so the title gets its room, but no narrower than
    // Theme.rowDetailShare of the row (or its text); the title elides then.
    // Made from implicit widths only, so it never depends on itself.
    readonly property int detailWidth: {
        if (detail === "")
            return 0;
        const natural = Math.ceil(detailLabel.implicitWidth);
        const others = (leadBox.visible ? leadBox.implicitWidth + line.spacing : 0) + ends.implicitWidth + line.spacing;
        const titleNeeds = Math.ceil(titleLabel.implicitWidth) + (tagRow.implicitWidth > 0 ? Theme.gap + tagRow.implicitWidth : 0);
        const room = width - padStart - Theme.rowPadding - others - line.spacing;
        return Math.min(natural, Math.max(Math.min(natural, Math.floor(Theme.rowDetailShare * width)), room - titleNeeds));
    }

    signal clicked
    signal secondaryClicked(int button)
    signal flashed

    function flash(): void {
        flashing = true;
        flashTimer.restart();
    }

    // `text` as StyledText with the `ranges` ([start, end) lists) in
    // accentInk; the text escaped (Markup.escaped), so it never reads as markup
    function marked(text: string, ranges: var): string {
        const sorted = Array.from(ranges).slice().sort((a, b) => a[0] - b[0]);
        let out = "";
        let at = 0;
        for (const r of sorted) {
            const from = Math.max(at, r[0]);
            const to = Math.min(text.length, r[1]);
            if (to <= from)
                continue;
            out += Markup.escaped(text.substring(at, from)) + `<font color="${Theme.accentInk}">` + Markup.escaped(text.substring(from, to)) + "</font>";
            at = to;
        }
        return out + Markup.escaped(text.substring(at));
    }

    Layout.fillWidth: true
    implicitWidth: line.implicitWidth + padStart + Theme.rowPadding
    // Expanded: the text's height (the actions' height, folded away until
    // the pointer comes, must not count)
    implicitHeight: expanded ? Math.max(Theme.rowHeight, texts.implicitHeight + 2 * Theme.rowExpandedInset, leadBox.implicitHeight + 2 * Theme.rowInset) : Math.max(subtitle !== "" ? Theme.rowHeightTall : Theme.rowHeight, leadBox.implicitHeight + 2 * Theme.rowInset)
    radius: Theme.rowRadius
    color: "transparent"
    opacity: enabled ? 1 : Theme.disabledOpacity

    SelectionFill {
        radius: root.radius
        selected: root.selected
        hovered: hover.hovered
    }

    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: Theme.accentSoft
        visible: root.flashing
    }

    Timer {
        id: flashTimer

        interval: Theme.flashDuration
        onTriggered: {
            root.flashing = false;
            root.flashed();
        }
    }

    HoverHandler {
        id: hover
    }

    TapHandler {
        onTapped: root.clicked()
    }

    TapHandler {
        acceptedButtons: Qt.RightButton | Qt.MiddleButton
        onTapped: (point, button) => root.secondaryClicked(button)
    }

    RowLayout {
        id: line

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: root.padStart
        anchors.rightMargin: Theme.rowPadding
        spacing: Theme.rowPadding

        Item {
            id: leadBox

            Layout.alignment: root.tall ? Qt.AlignTop : 0
            visible: root.leadSlot || implicitWidth > 0
            implicitWidth: root.leadSlot ? Theme.rowSlotWidth : childrenRect.width
            implicitHeight: root.leadSlot ? Theme.rowIconSize : childrenRect.height
        }

        ColumnLayout {
            id: texts

            Layout.fillWidth: true
            // A picture stands further apart from the text under it
            spacing: mediaBox.visible ? Theme.gap : Theme.gapTight

            // Its implicit size is its item's; the layout sizes it (narrower
            // when the text's room is) and the item follows
            Loader {
                id: mediaBox

                active: root.expanded && root.media !== null
                visible: active
                sourceComponent: root.media
            }

            RowLayout {
                Layout.fillWidth: true
                // A picture's row may have no title, only its caption
                visible: root.title !== "" || !mediaBox.visible
                spacing: Theme.gap

                Rectangle {
                    visible: root.mark
                    implicitWidth: Theme.markSize
                    implicitHeight: Theme.markSize
                    radius: width / 2
                    color: Theme.accentInk
                }

                Label {
                    id: titleLabel

                    // As wide as the text, so the tag sits right after it;
                    // shrinks (elides) when the row is short of room. Whole
                    // pixels: the layout rounds a fractional width down and
                    // the text would elide.
                    Layout.fillWidth: true
                    Layout.maximumWidth: Math.ceil(implicitWidth)
                    visible: root.title !== ""
                    text: root.titleMatches.length > 0 ? root.marked(root.title, root.titleMatches) : root.title
                    textFormat: root.titleMatches.length > 0 ? Text.StyledText : Text.PlainText
                    mono: root.mono
                    color: root.muted ? Theme.inkMuted : Theme.ink
                    elide: root.expanded ? Text.ElideRight : root.titleElide
                    wrapMode: root.expanded ? Text.Wrap : Text.NoWrap
                    // Wrapped lines further apart; a title that fits keeps
                    // its height, so it sits where an unexpanded row's does
                    lineHeight: root.titleWraps ? Theme.wrapLineHeight : 1

                    Binding on maximumLineCount {
                        when: root.expanded
                        value: Theme.rowExpandedLines
                    }
                }

                RowLayout {
                    id: tagRow

                    // Only as wide as its items (a nested layout fills by default)
                    Layout.fillWidth: false
                    spacing: Theme.gap
                }

                // Takes the room the title doesn't need: without an item
                // that can grow, a layout spreads the room around its items
                Item {
                    Layout.fillWidth: true
                }
            }

            Label {
                Layout.fillWidth: true
                visible: root.subtitle !== ""
                text: root.subtitleMatches.length > 0 ? root.marked(root.subtitle, root.subtitleMatches) : root.subtitle
                textFormat: root.subtitleMatches.length > 0 ? Text.StyledText : Text.PlainText
                // Under a picture it is the picture's caption
                color: mediaBox.visible ? Theme.inkDim : root.subtitleColor
                mono: root.subtitleMono
                font.pixelSize: root.subtitleMono ? Theme.tinyFontSize : Theme.smallFontSize
            }
        }

        Label {
            id: detailLabel

            Layout.preferredWidth: root.detailWidth
            Layout.maximumWidth: root.detailWidth
            Layout.alignment: root.tall ? Qt.AlignTop : 0
            visible: root.detail !== ""
            horizontalAlignment: Text.AlignRight
            text: root.detailMatches.length > 0 ? root.marked(root.detail, root.detailMatches) : root.detail
            textFormat: root.detailMatches.length > 0 ? Text.StyledText : Text.PlainText
            color: Theme.inkMuted
            font.pixelSize: Theme.smallFontSize
        }

        // The right end: the trailing items, or the actions in their place
        RowLayout {
            id: ends

            // Only as wide as its items (a nested layout fills by default)
            Layout.fillWidth: false
            Layout.alignment: root.tall ? Qt.AlignTop : 0
            spacing: 0

            RowLayout {
                id: trailingRow

                Layout.fillWidth: false
                visible: !root.showActions
                spacing: Theme.rowPadding
            }

            // Folded to no width while hidden rather than made invisible: a
            // layout that isn't visible doesn't follow its items, so an
            // action that turned visible meanwhile would never count
            RowLayout {
                id: actionsRow

                Layout.fillWidth: false
                Layout.preferredWidth: root.showActions ? implicitWidth : 0
                Layout.maximumWidth: root.showActions ? implicitWidth : 0
                opacity: root.showActions ? 1 : 0
                enabled: root.showActions
                spacing: Theme.gap
            }
        }
    }
}
