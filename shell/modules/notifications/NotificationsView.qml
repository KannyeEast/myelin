pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.controls
import qs.island
import qs.lib
import qs.patterns
import qs.services
import qs.theme
import qs.widgets

import "History.js" as History

// Notifications: Do not disturb, the history and the muted apps. The Do not
// disturb row says its state ("Off", "On until HH:mm", "On until turned
// off"); its switch toggles it (Notifications.toggleDnd: on for
// notifications.dnd.duration, 0 until turned off). Under it "−1h" (the
// first notifications.dnd.steps entry less, Notifications.subtractDnd;
// dimmed unless it is on with an end), a button per step ("+1h": that much
// more, Notifications.addDnd), with notifications.dnd.morning "Until HH:MM",
// and ∞ (on until turned off; primary while it is), Clear all at the row's
// right end (one click, nothing asks first). While it is on the dock's bell
// shows a moon (its count stays). The history goes newest first
// (History.js; with notifications.history.criticalFirst critical ones
// first), grouped by app (notifications.history.group): each app a card, its
// header with the app's icon and name, and with more than one entry " · n"
// and a chevron that opens the group; closed it shows its first entry. An
// entry: its picture or nothing (the app's icon is on the header), the
// summary on one line (red for a critical one), two lines of the body, a
// progress bar with its percent, its age at the right. The pointer swaps an
// entry's age for ×, and shows Mute (bell-off) and Clear (×) on a header,
// before its chevron. Not grouped: one list without cards, the app's name
// before each summary. The muted apps: one closed row at the bottom, opened
// it lists them with Unmute. Everything scrolls within the panel's height.
// Opening this view marks all as seen (NotificationSource).
//
// One entry is selected: the first on opening, or the one whose peek was
// clicked (Notifications.focusId; its group opens); the pointer selects
// nothing by passing. The selected entry has four lines of the body and,
// while the app's notification lives, its actions as buttons (the default
// one primary); the selection fill only once a key or a click on an entry
// came (`fillShown`; notifications.history.markOnOpen: from the start).
// Up/Down move over the entries shown (stopping at the ends; the first one
// while the fill is hidden only shows it), Right/Left open or close the
// selected entry's group (closing selects its first), Enter runs the
// default action (without one: the state its notifications.clickOpens rule
// names, else nothing), Delete dismisses it, Shift+Delete clears its app, m
// mutes its app. A click on an entry selects it, a click on the selected
// one acts as Enter once its fill shows (without it the click only shows
// it; notifications.history.click "action": the first click acts); a click
// on a link in its text only opens the link. The selection stays on its
// entry while others come and go (an arrival that would hide it in its
// closed group opens the group); one dismissed passes it to the next entry
// (the last: the one before), a group the user closes to the group's first.
// Only a key, a click or a peek click scrolls the list to the selection.
// F1 or "?" shows the keys (KeyHelp, from `keyList`); any key closes it.
// Esc and the rest go on to the island. No text field: the view takes the
// focus inside the island's focus scope while it is active.
PanelView {
    id: root

    // The dock's bell: the unread count (dock.badges), pulsing once for each
    // notification that arrives while the bar or a panel is open; a moon in
    // its place during Do not disturb
    dockLive: ({
            path: Notifications.dnd ? Icons.moon : undefined,
            count: Settings.dock.badges ? Notifications.unread : 0,
            pulses: root.pulses
        })
    // Notifications that arrived while the bar or a panel was open
    property int pulses: 0

    Connections {
        target: Notifications

        function onArrived(): void {
            if (IslandState.rank(IslandState.mode) >= 2)
                root.pulses++;
        }
    }

    // Groups opened to show all their entries, by app key
    property var openGroups: ({})
    // The muted apps' list is open; closed each time the view opens
    property bool mutedOpen: false
    // The key help shows in place of the list
    property alias helpOpen: help.open

    readonly property bool grouped: Settings.notifications.history.group
    readonly property bool criticalFirst: Settings.notifications.history.criticalFirst
    // The muted apps' row lines up with the cards' content
    readonly property int cardInset: grouped ? Theme.groupPadding : 0
    // [{ key, appName, appIcon, entries }]
    readonly property var groups: History.groups(Notifications.history, criticalFirst)
    // The entries shown, top to bottom: what Up and Down walk
    readonly property var shownEntries: History.visible(groups, openGroups, grouped, criticalFirst)
    // The selected entry's id (new entries move it, the id stays) and its
    // index in shownEntries; "" and -1 while none is shown. follow() keeps
    // the index in step.
    property string selectedId: ""
    property int selectedIndex: -1
    // The selected entry's row, for reveal()
    property Item selectedRow: null
    // A key, a click or a peek chose the selection: reveal() brings its row
    // into view (also once it has grown). A change of the list (arrivals,
    // dismissals, a group opened or closed) or the user scrolling ends it,
    // so rows made anew never scroll the list.
    property bool revealPending: false
    // That reveal also shows Theme.scrollAhead entries past the row (a move
    // key, moveBy)
    property bool revealAhead: false
    // The group the user just closed (setGroup); follow() reads it once
    property string closedKey: ""
    // The selected entry shows the selection fill: false on opening and
    // after a peek click (unless notifications.history.markOnOpen), true
    // once a key or a click on an entry came
    property bool fillShown: false

    // The keys and what they do; the key help lists them. Read with press()
    // below, which it describes.
    readonly property var keyList: [
        {
            keys: "↑ ↓",
            text: "Move the selection"
        }
    ].concat(grouped ? [
            {
                keys: "→ ←",
                text: "Open or close its group"
            }
        ] : []).concat([
        {
            keys: "Enter",
            text: "Run its default action"
        },
        {
            keys: "Delete",
            text: "Dismiss it"
        },
        {
            keys: "Shift+Delete",
            text: "Clear its app"
        },
        {
            keys: "m",
            text: "Mute its app"
        },
        {
            keys: "Esc",
            text: "Close"
        },
        {
            keys: "F1 · ?",
            text: "These keys"
        }
    ])

    onActiveChanged: {
        if (active)
            opened();
    }
    // Made while already active (the gallery remakes its views)
    Component.onCompleted: {
        if (active)
            opened();
    }

    onShownEntriesChanged: follow()

    Connections {
        target: Notifications

        // A peek click sets it once this view is open (after
        // openPeekTarget); opened() takes one set before
        function onFocusIdChanged(): void {
            if (root.active && Notifications.focusId !== "")
                root.takeFocusId();
        }
    }

    Keys.onPressed: event => {
        event.accepted = root.press(event);
    }

    // Opening: help and muted list closed, the first entry selected (the
    // list at the top) or the one a peek click asked for, the keyboard here
    function opened(): void {
        help.open = false;
        mutedOpen = false;
        fillShown = Settings.notifications.history.markOnOpen;
        selectAt(0);
        if (Notifications.focusId !== "")
            takeFocusId();
        forceActiveFocus();
    }

    // Selects the entry Notifications.focusId names (opening its group when
    // closed hides it) and clears it
    function takeFocusId(): void {
        const id = Notifications.focusId;
        Notifications.focusId = "";
        fillShown = Settings.notifications.history.markOnOpen;
        const g = grouped ? groups.find(x => x.entries.some(e => e.entryId === id)) : null;
        if (g && g.entries[0].entryId !== id)
            setGroup(g.key, true);
        selectId(id);
    }

    // Selects the entry at `index` in shownEntries (kept within the ends)
    // and brings it into view
    function selectAt(index: int): void {
        place(index);
        revealSoon(false);
    }

    // Up or Down: the selection `delta` entries on, brought into view with
    // the entries past it
    function moveBy(delta: int): void {
        place(selectedIndex + delta);
        revealSoon(true);
    }

    // selectAt() without moving the list
    function place(index: int): void {
        const list = shownEntries;
        if (list.length === 0) {
            selectedId = "";
            selectedIndex = -1;
            return;
        }
        selectedIndex = Math.max(0, Math.min(list.length - 1, index));
        selectedId = list[selectedIndex].entryId;
    }

    function selectId(id: string): void {
        const i = shownEntries.findIndex(e => e.entryId === id);
        if (i >= 0)
            selectAt(i);
    }

    // The shown entries changed: the selection stays on its entry. Hidden in
    // a group the user closed it goes to the group's first; hidden because
    // another entry came first in its closed group, that group opens. Gone,
    // it goes to the entry now at its place (the last one when it was the
    // last). The list stays where it is.
    function follow(): void {
        revealPending = false;
        const closed = closedKey;
        closedKey = "";
        const i = shownEntries.findIndex(e => e.entryId === selectedId);
        if (i >= 0) {
            selectedIndex = i;
            return;
        }
        const g = groups.find(x => x.entries.some(e => e.entryId === selectedId));
        // Opened after this change signal: follow() runs inside the update
        // of shownEntries, which reads openGroups, so writing it here would
        // re-enter that binding (a binding loop); the next follow() then
        // finds the entry
        if (g && g.key !== closed)
            Qt.callLater(root.setGroup, g.key, true);
        else if (g)
            place(shownEntries.findIndex(e => e.entryId === g.entries[0].entryId));
        else
            place(selectedIndex);
    }

    function revealSoon(ahead: bool): void {
        revealPending = true;
        revealAhead = ahead;
        Qt.callLater(reveal);
    }

    // The selected row in view (the first one with the top row above it;
    // grouped, with the card's padding under it, so the last one of a card
    // shows the card's bottom; revealAhead: with Theme.scrollAhead two-line
    // rows past it), while revealPending; called again whenever that row
    // moves or grows (the layout places it after the selection changed)
    function reveal(): void {
        const r = selectedRow;
        if (!revealPending || r === null || !active)
            return;
        if (selectedIndex <= 0) {
            scroll.contentY = 0;
            return;
        }
        const top = r.mapToItem(list, 0, 0).y;
        scroll.contentY = Reveal.span(scroll.contentY, scroll.height, scroll.contentHeight, 0, top, top + r.height + cardInset, revealAhead ? Theme.scrollAhead * Theme.rowHeightTall : 0);
    }

    // A row became the selected one
    function rowSelected(r: Item): void {
        selectedRow = r;
        Qt.callLater(reveal);
    }

    function toggleGroup(key: string): void {
        setGroup(key, openGroups[key] !== true);
    }

    function setGroup(key: string, open: bool): void {
        if (!open && openGroups[key] === true)
            closedKey = key;
        const next = Object.assign({}, openGroups);
        next[key] = open;
        openGroups = next;
    }

    // Right (`open`) or Left on entry `e`: opens or closes its group when it
    // has more than one entry (follow() moves a selection a closed group
    // hides to its first)
    function openGroupOf(e: var, open: bool): void {
        if (!grouped || e === null)
            return;
        const g = groups.find(x => x.key === e.appKey);
        if (g && g.entries.length > 1)
            setGroup(g.key, open);
    }

    // Enter, or a click that acts: the default action; without one the state
    // the entry's notifications.clickOpens rule names, else nothing
    function activate(e: var): void {
        if (Notifications.invoke(e, "default"))
            return;
        const target = Notifications.clickTarget(e);
        if (target !== "")
            IslandState.open(target);
    }

    // A click on an entry (not on a link or a button): selects it; acts on
    // the selected one once its fill shows (a click on it without the fill
    // only shows it), or at once with history.click "action"
    function clicked(e: var): void {
        const acts = (fillShown && e.entryId === selectedId) || Settings.notifications.history.click === "action";
        fillShown = true;
        selectId(e.entryId);
        if (acts)
            activate(e);
    }

    // The view's keys (keyList), each bringing the selection into view and
    // showing its fill; the rest goes on to the island. With the key help
    // open any key only closes it.
    function press(event: var): bool {
        const helpWasOpen = help.open;
        if (help.keys(event, true) || helpWasOpen)
            return true;
        // Only a move (moveBy) shows the entries past the selection
        revealAhead = false;
        const handled = handleKey(event);
        if (handled) {
            fillShown = true;
            revealSoon(revealAhead);
        }
        return handled;
    }

    function handleKey(event: var): bool {
        if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))
            return false;
        const shift = (event.modifiers & Qt.ShiftModifier) !== 0;
        const e = shownEntries[selectedIndex] ?? null;
        switch (event.key) {
        case Qt.Key_Up:
        case Qt.Key_Down:
            // The fill hidden: this one only shows it (press())
            if (fillShown)
                moveBy(event.key === Qt.Key_Up ? -1 : 1);
            return true;
        case Qt.Key_Right:
        case Qt.Key_Left:
            openGroupOf(e, event.key === Qt.Key_Right);
            return true;
        case Qt.Key_Return:
        case Qt.Key_Enter:
            if (e !== null)
                activate(e);
            return true;
        case Qt.Key_Delete:
            if (e !== null && shift)
                Notifications.dismissGroup(e.appKey);
            else if (e !== null)
                Notifications.dismiss(e);
            return true;
        case Qt.Key_M:
            if (shift)
                return false;
            if (e !== null)
                Notifications.muteApp(e.appKey);
            return true;
        }
        return false;
    }

    function toggleMuted(): void {
        mutedOpen = !mutedOpen;
    }

    // An app's header, at the top of its card: its icon and name; with more
    // than one entry " · n" and a chevron (right closed, down open), and a
    // click opens or closes the group. Under the pointer Mute and Clear show
    // before the chevron. The card's padding above, below and right of them.
    component GroupHeader: Item {
        id: header

        required property var group
        readonly property int count: group.entries.length
        readonly property bool open: root.openGroups[group.key] === true
        // Its icon: the notifications' own, else the desktop entry's
        readonly property var app: Notifications.appInfo(group.key)

        Layout.fillWidth: true
        implicitHeight: Theme.groupHeaderHeight

        HoverFill {
            radius: Theme.groupInnerRadius
            color: Theme.hover
            shown: hover.hovered
        }

        HoverHandler {
            id: hover
        }

        TapHandler {
            enabled: header.count > 1
            onTapped: root.toggleGroup(header.group.key)
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Theme.gapMedium
            anchors.rightMargin: Theme.groupPadding
            spacing: Theme.gapMedium

            NotificationIcon {
                size: Theme.iconMedium
                image: header.app.image
                icon: header.app.icon
                app: header.group.appName
            }

            // The name (cut first when the room is short), the count right
            // after it
            Item {
                Layout.fillWidth: true
                implicitHeight: name.implicitHeight

                Label {
                    id: name

                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, parent.width - (count.visible ? count.implicitWidth : 0))
                    text: header.group.appName
                    textFormat: Text.PlainText
                    color: Theme.inkDim
                    font.pixelSize: Theme.smallFontSize
                }

                Label {
                    id: count

                    anchors.verticalCenter: parent.verticalCenter
                    x: name.width
                    visible: header.count > 1
                    text: " · " + header.count
                    textFormat: Text.PlainText
                    color: Theme.inkMuted
                    tabular: true
                    font.pixelSize: Theme.smallFontSize
                }
            }

            RowLayout {
                spacing: Theme.gapSmall

                IconButton {
                    visible: hover.hovered
                    icon: Icons.bellOff
                    name: "Mute " + header.group.appName
                    onClicked: Notifications.muteApp(header.group.key)
                }

                IconButton {
                    visible: hover.hovered
                    icon: Icons.x
                    name: "Clear " + header.group.appName
                    onClicked: Notifications.dismissGroup(header.group.key)
                }

                // In a box as big as the buttons, so they and the chevron
                // line up from card to card
                Item {
                    visible: header.count > 1
                    implicitWidth: Theme.iconButtonSize
                    implicitHeight: Theme.iconButtonSize

                    Icon {
                        anchors.centerIn: parent
                        width: Theme.iconSmall
                        height: Theme.iconSmall
                        path: header.open ? Icons.chevronDown : Icons.chevronRight
                        color: Theme.inkMuted
                    }
                }
            }
        }
    }

    // One notification, in its app's card (grouped) or the list. `showApp`:
    // the app's name before the summary (no header above it).
    component EntryRow: Item {
        id: row

        required property NotificationEntry entry
        property bool showApp: false
        readonly property bool selected: entry.entryId === root.selectedId

        Layout.fillWidth: true
        implicitHeight: content.implicitHeight + 2 * Theme.gap

        onSelectedChanged: {
            if (selected)
                root.rowSelected(row);
        }
        onYChanged: {
            if (selected)
                root.rowSelected(row);
        }
        onHeightChanged: {
            if (selected)
                root.rowSelected(row);
        }
        Component.onCompleted: {
            if (selected)
                root.rowSelected(row);
        }

        SelectionFill {
            radius: root.grouped ? Theme.groupInnerRadius : Theme.rowRadius
            selected: row.selected && root.fillShown
            hovered: hover.hovered
        }

        HoverHandler {
            id: hover
        }

        TapHandler {
            onTapped: if (body.hoveredLink === "")
                root.clicked(row.entry)
        }

        RowLayout {
            id: content

            x: Theme.gapMedium
            y: Theme.gap
            width: row.width - 2 * Theme.gapMedium
            spacing: Theme.rowPadding

            // Its room stays without a picture: the text lines up
            NotificationIcon {
                Layout.alignment: Qt.AlignTop
                fallback: false
                radius: Theme.peekPictureRadius
                image: row.entry.image
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignTop
                spacing: 0

                Label {
                    Layout.fillWidth: true
                    text: row.showApp ? row.entry.appName + " · " + row.entry.summary : row.entry.summary
                    textFormat: Text.PlainText
                    color: row.entry.critical ? Theme.bad : Theme.ink
                }

                Label {
                    id: body

                    Layout.fillWidth: true
                    visible: text !== ""
                    text: Notifications.styledText(History.bodyLine(row.entry))
                    textFormat: Text.StyledText
                    linkColor: Theme.accentInk
                    color: Theme.inkDim
                    font.pixelSize: Theme.smallFontSize
                    wrapMode: Text.Wrap
                    maximumLineCount: row.selected ? 4 : 2
                    lineHeightMode: Text.FixedHeight
                    lineHeight: Theme.bodyLineHeight
                    onLinkActivated: link => Notifications.openLink(link)
                }

                Track {
                    Layout.fillWidth: true
                    Layout.topMargin: Theme.gap
                    visible: row.entry.progress >= 0
                    color: Theme.track
                    value: row.entry.progress / 100
                }

                // On the selected entry, while the app's notification lives
                // (restored entries have none)
                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: Theme.gapMedium
                    visible: row.selected && row.entry.actions.length > 0
                    spacing: Theme.gap

                    Repeater {
                        model: row.selected ? row.entry.actions : []

                        Button {
                            required property var modelData

                            kind: History.actionKind(modelData)
                            text: History.actionLabel(modelData)
                            onClicked: Notifications.invoke(row.entry, modelData.identifier)
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                    }
                }
            }

            // Its age, or under the pointer × in its place; as wide and high
            // as the wider of the two, so the swap moves nothing
            Item {
                Layout.alignment: Qt.AlignTop
                implicitWidth: Math.max(age.implicitWidth, dismiss.implicitWidth)
                implicitHeight: dismiss.implicitHeight

                Label {
                    id: age

                    anchors.right: parent.right
                    visible: !hover.hovered
                    text: History.age(Clock.now.getTime(), row.entry.time)
                    color: Theme.inkMuted
                    tabular: true
                    font.pixelSize: Theme.tinyFontSize
                }

                IconButton {
                    id: dismiss

                    anchors.right: parent.right
                    visible: hover.hovered
                    icon: Icons.x
                    name: "Dismiss"
                    onClicked: Notifications.dismiss(row.entry)
                }
            }
        }
    }

    spacing: Theme.gap

    Flickable {
        id: scroll

        Layout.fillWidth: true
        visible: !root.helpOpen
        Layout.preferredHeight: Math.min(contentHeight, Theme.panelMaxHeight - 2 * root.padding)
        clip: true
        contentHeight: list.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height
        onMovementStarted: root.revealPending = false

        ScrollFade {
            flick: scroll
        }

        ColumnLayout {
            id: list

            width: scroll.width
            spacing: 0

            ItemRow {
                title: "Do not disturb"
                subtitle: History.dndText(Notifications.dnd, Notifications.dndUntil, Clock.now)

                trailing: Switch {
                    name: "Do not disturb"
                    checked: Notifications.dnd
                    onToggled: Notifications.toggleDnd()
                }
            }

            // Under it the buttons that set its time, Clear all at the right.
            // The minus stays in place while it can't act, so the others
            // never move.
            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: Theme.rowPadding
                Layout.rightMargin: Theme.gapSmall
                Layout.topMargin: Theme.gapSmall
                Layout.bottomMargin: Theme.gap
                spacing: Theme.gap

                Button {
                    readonly property int step: Settings.notifications.dnd.steps[0] ?? 0

                    visible: step > 0
                    enabled: Notifications.dnd && Notifications.dndUntil > 0
                    text: "−" + History.stepLabel(step).slice(1)
                    onClicked: Notifications.subtractDnd(step)
                }

                Repeater {
                    model: Settings.notifications.dnd.steps

                    Button {
                        required property int modelData

                        text: History.stepLabel(modelData)
                        onClicked: Notifications.addDnd(modelData)
                    }
                }

                Button {
                    visible: Settings.notifications.dnd.morning !== ""
                    text: "Until " + Settings.notifications.dnd.morning
                    onClicked: Notifications.setDndUntilMorning()
                }

                Button {
                    kind: Notifications.dnd && Notifications.dndUntil <= 0 ? "primary" : "secondary"
                    text: "∞"
                    onClicked: Notifications.setDnd(true, 0)
                }

                Item {
                    Layout.fillWidth: true
                }

                Button {
                    visible: Notifications.history.length > 0
                    text: "Clear all"
                    onClicked: Notifications.clear()
                }
            }

            EmptyState {
                Layout.preferredHeight: Theme.emptyHeight
                visible: Notifications.history.length === 0
                text: "Nothing new"
            }

            Repeater {
                model: root.grouped ? [] : root.shownEntries

                EntryRow {
                    required property NotificationEntry modelData

                    entry: modelData
                    showApp: true
                }
            }

            // The cards, one per app
            ColumnLayout {
                Layout.fillWidth: true
                visible: root.grouped
                spacing: Theme.groupGap

                Repeater {
                    model: root.grouped ? root.groups : []

                    Rectangle {
                        id: appGroup

                        required property var modelData

                        Layout.fillWidth: true
                        implicitHeight: card.implicitHeight + 2 * Theme.groupPadding
                        radius: Theme.groupRadius
                        color: Theme.fillSubtle

                        ColumnLayout {
                            id: card

                            x: Theme.groupPadding
                            y: Theme.groupPadding
                            width: appGroup.width - 2 * Theme.groupPadding
                            spacing: 0

                            GroupHeader {
                                group: appGroup.modelData
                            }

                            Repeater {
                                model: History.shown(appGroup.modelData, root.openGroups)

                                EntryRow {
                                    required property NotificationEntry modelData

                                    entry: modelData
                                }
                            }
                        }
                    }
                }
            }

            // The muted apps: "Muted · n apps" under a hairline, a click
            // opens their list
            ColumnLayout {
                Layout.fillWidth: true
                Layout.topMargin: Theme.mutedGap
                visible: Notifications.mutedApps.length > 0
                spacing: 0

                Hairline {}

                Item {
                    Layout.fillWidth: true
                    implicitHeight: Theme.mutedHeaderHeight

                    TapHandler {
                        onTapped: root.toggleMuted()
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Theme.gapMedium + root.cardInset
                        anchors.rightMargin: Theme.gap + root.cardInset
                        spacing: Theme.gapMedium

                        Icon {
                            implicitWidth: Theme.iconSmall
                            implicitHeight: Theme.iconSmall
                            path: Icons.bell
                            color: Theme.inkMuted
                        }

                        Label {
                            Layout.fillWidth: true
                            text: "Muted · " + Notifications.mutedApps.length + (Notifications.mutedApps.length === 1 ? " app" : " apps")
                            textFormat: Text.PlainText
                            color: Theme.inkMuted
                            tabular: true
                            font.pixelSize: Theme.smallFontSize
                        }

                        Icon {
                            implicitWidth: Theme.iconSmall
                            implicitHeight: Theme.iconSmall
                            path: root.mutedOpen ? Icons.chevronDown : Icons.chevronRight
                            color: Theme.inkMuted
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    visible: root.mutedOpen
                    spacing: Theme.rowGap

                    Repeater {
                        model: root.mutedOpen ? Notifications.mutedApps : []

                        RowLayout {
                            id: muted

                            required property string modelData
                            readonly property var app: Notifications.appInfo(modelData)

                            Layout.fillWidth: true
                            Layout.leftMargin: Theme.rowPadding + root.cardInset
                            Layout.rightMargin: Theme.rowPadding + root.cardInset
                            Layout.preferredHeight: Theme.mutedRowHeight
                            spacing: Theme.rowPadding

                            NotificationIcon {
                                size: Theme.iconMedium
                                image: muted.app.image
                                icon: muted.app.icon
                                app: muted.app.name
                            }

                            Label {
                                Layout.fillWidth: true
                                text: muted.app.name
                                textFormat: Text.PlainText
                                color: Theme.inkDim
                            }

                            Button {
                                text: "Unmute"
                                onClicked: Notifications.unmuteApp(muted.modelData)
                            }
                        }
                    }
                }
            }
        }
    }

    KeyHelp {
        id: help

        rows: root.keyList
    }
}
