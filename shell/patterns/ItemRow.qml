import QtQuick
import QtQuick.Layouts

import qs.controls
import qs.theme
import qs.widgets

// A row in a panel list (an app, a network, a device, an entry): `lead` (an
// icon or picture; Theme.rowIconSize keeps the row one line high),
// `title`, `subtitle` (makes it a two-line row), `tag` (small items right
// after the title, e.g. a lock), `detail` (a muted text on the right, e.g.
// an app's generic name), `trailing` (values and marks on the right) and
// `actions` (buttons). The actions show only while the pointer is on the
// row or it is `selected`, and the trailing items give them their place
// meanwhile; the detail stays. When the row is short of room the detail
// shrinks first (eliding), down to Theme.rowDetailShare of the row, then the
// title elides. `titleMatches` and `detailMatches` light letters of the
// title and the detail in accentInk: lists of [start, end) ranges (the
// launcher's matched letters). Hover fill fades in and out; a selected row
// has the selection fill; flash() lights the row for Theme.flashDuration,
// then emits `flashed` (an action confirmed before the island closes). A
// click emits `clicked`, a right or middle click `secondaryClicked` with
// its button; a click on a control in the row is the control's own
// (controls grab the press). `muted` dims the title (a result still
// pending); `ink` is the colour for a glyph in the lead (accentInk, dimmed
// with the title). `mono` sets the title in the mono font (a command, a
// calculation). Disabled: dimmed, no clicks.
//
// Named ItemRow, not Row: a view importing qs.patterns would get it in
// place of QtQuick's Row.
Rectangle {
    id: root

    property string title: ""
    property string subtitle: ""
    property string detail: ""
    property var titleMatches: []
    property var detailMatches: []
    property bool selected: false
    property bool muted: false
    property bool mono: false
    property alias lead: leadBox.data
    property alias tag: tagRow.data
    property alias trailing: trailingRow.data
    property alias actions: actionsRow.data

    readonly property bool hovered: hover.hovered
    // Some action is there to show (RowLayout skips hidden items)
    readonly property bool hasActions: actionsRow.implicitWidth > 0
    readonly property bool showActions: hasActions && (hover.hovered || selected)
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
        const room = width - 2 * Theme.rowPadding - others - line.spacing;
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
    // accentInk; &, < and > escaped, so the text itself never reads as markup
    function marked(text: string, ranges: var): string {
        const esc = t => t.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
        const sorted = Array.from(ranges).slice().sort((a, b) => a[0] - b[0]);
        let out = "";
        let at = 0;
        for (const r of sorted) {
            const from = Math.max(at, r[0]);
            const to = Math.min(text.length, r[1]);
            if (to <= from)
                continue;
            out += esc(text.substring(at, from)) + `<font color="${Theme.accentInk}">` + esc(text.substring(from, to)) + "</font>";
            at = to;
        }
        return out + esc(text.substring(at));
    }

    Layout.fillWidth: true
    implicitWidth: line.implicitWidth + 2 * Theme.rowPadding
    implicitHeight: Math.max(subtitle !== "" ? Theme.rowHeightTall : Theme.rowHeight, leadBox.implicitHeight + 2 * Theme.rowInset)
    radius: Theme.rowRadius
    color: selected ? Theme.selection : "transparent"
    opacity: enabled ? 1 : Theme.disabledOpacity

    Behavior on color {
        ColorAnimation {
            duration: Theme.quickDuration
        }
    }

    HoverFill {
        radius: root.radius
        color: Theme.hover
        shown: hover.hovered && !root.selected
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
        anchors.leftMargin: Theme.rowPadding
        anchors.rightMargin: Theme.rowPadding
        spacing: Theme.rowPadding

        Item {
            id: leadBox

            visible: implicitWidth > 0
            implicitWidth: childrenRect.width
            implicitHeight: childrenRect.height
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Theme.gapTight

            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.gap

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
                text: root.subtitle
                textFormat: Text.PlainText
                color: Theme.inkMuted
                font.pixelSize: Theme.smallFontSize
            }
        }

        Label {
            id: detailLabel

            Layout.preferredWidth: root.detailWidth
            Layout.maximumWidth: root.detailWidth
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
