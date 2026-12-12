pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.island
import qs.services
import qs.theme
import qs.widgets

// Notifications: Do not disturb, muted apps and the history, grouped by app
// (notifications.history.group). A group shows its newest entry until opened.
// An entry shows its text, age, progress and, while the app's notification
// lives, its actions; a click on it runs its "default" action. Everything
// scrolls within the panel's height. Opening this view marks all as seen
// (shell.qml).
PanelView {
    id: root

    // Groups opened to show all their entries, by app key
    property var openGroups: ({})

    readonly property bool grouped: Settings.notifications.history.group
    // [{ key, appName, appIcon, image, entries }], newest group first
    readonly property var groups: {
        const byKey = {};
        const out = [];
        for (const e of Notifications.history) {
            let g = byKey[e.appKey];
            if (!g) {
                g = byKey[e.appKey] = {
                    key: e.appKey,
                    appName: e.appName,
                    appIcon: e.appIcon,
                    entries: []
                };
                out.push(g);
            }
            g.entries.push(e);
        }
        return out;
    }

    // "now", "5m", "2h", "3d"; follows the clock's minute tick
    function age(time: real): string {
        const s = (Clock.now.getTime() - time) / 1000;
        if (s < 60)
            return "now";
        if (s < 3600)
            return Math.floor(s / 60) + "m";
        if (s < 86400)
            return Math.floor(s / 3600) + "h";
        return Math.floor(s / 86400) + "d";
    }

    function dndText(): string {
        if (!Notifications.dnd)
            return "Off";
        if (Notifications.dndUntil <= 0)
            return "On until turned off";
        const until = new Date(Notifications.dndUntil);
        const sameDay = until.toDateString() === Clock.now.toDateString();
        return "On until " + Qt.formatDateTime(until, sameDay ? "HH:mm" : "ddd HH:mm");
    }

    function toggleGroup(key: string): void {
        const open = Object.assign({}, openGroups);
        open[key] = !open[key];
        openGroups = open;
    }

    // Small clickable text in a row. Rows are clickable too: the row checks
    // `hovered` so a click here doesn't also count as one on the row.
    component TextAction: Label {
        id: action

        readonly property bool hovered: actionHover.hovered

        signal clicked

        color: actionHover.hovered ? Theme.accent : Theme.inkDim
        font.pixelSize: Theme.smallFontSize

        HoverHandler {
            id: actionHover
        }

        TapHandler {
            onTapped: action.clicked()
        }
    }

    // An icon that acts on a click, sized like a TextAction's text
    component IconAction: Icon {
        id: iconAction

        readonly property bool hovered: iconActionHover.hovered

        signal clicked

        implicitWidth: Theme.smallFontSize
        implicitHeight: Theme.smallFontSize
        color: iconActionHover.hovered ? Theme.accent : Theme.inkDim

        HoverHandler {
            id: iconActionHover
            margin: 2
        }

        TapHandler {
            margin: 2
            onTapped: iconAction.clicked()
        }
    }

    // One notification: picture, text, age, progress, actions, dismiss and
    // (outside groups) mute
    component EntryRow: Rectangle {
        id: row

        required property NotificationEntry entry
        // Shows the app's name and a mute action (no group header above)
        property bool showApp: false

        readonly property bool busy: dismissAction.hovered || muteAction.hovered || body.hoveredLink !== "" || actionsRow.hovered

        Layout.fillWidth: true
        implicitHeight: content.implicitHeight + 16
        radius: Theme.rowRadius
        color: hover.hovered ? Theme.hover : "transparent"

        HoverHandler {
            id: hover
        }

        TapHandler {
            onTapped: if (!row.busy)
                Notifications.invoke(row.entry, "default")
        }

        ColumnLayout {
            id: content

            x: 10
            y: 8
            width: row.width - 20
            spacing: 4

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                NotificationIcon {
                    Layout.alignment: Qt.AlignTop
                    size: 28
                    image: row.entry.image
                    icon: row.entry.appIcon
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    Label {
                        Layout.fillWidth: true
                        visible: row.showApp
                        text: row.entry.appName
                        color: Theme.inkDim
                        font.pixelSize: Theme.tinyFontSize
                        textFormat: Text.PlainText
                    }

                    Label {
                        Layout.fillWidth: true
                        text: row.entry.summary
                        color: row.entry.critical ? Theme.bad : Theme.ink
                        font.weight: Font.DemiBold
                        textFormat: Text.PlainText
                    }

                    Label {
                        id: body

                        Layout.fillWidth: true
                        visible: row.entry.body !== ""
                        text: Notifications.styledText(row.entry.body)
                        textFormat: Text.StyledText
                        linkColor: Theme.accent
                        color: Theme.inkDim
                        font.pixelSize: Theme.smallFontSize
                        wrapMode: Text.Wrap
                        maximumLineCount: 4
                        onLinkActivated: link => Notifications.openLink(link)
                    }
                }

                ColumnLayout {
                    Layout.alignment: Qt.AlignTop
                    spacing: 4

                    Label {
                        Layout.alignment: Qt.AlignRight
                        text: root.age(row.entry.time)
                        color: Theme.inkMuted
                        font.pixelSize: Theme.tinyFontSize
                    }

                    IconAction {
                        id: dismissAction

                        Layout.alignment: Qt.AlignRight
                        path: Icons.x
                        onClicked: Notifications.dismiss(row.entry)
                    }

                    TextAction {
                        id: muteAction

                        Layout.alignment: Qt.AlignRight
                        visible: row.showApp
                        text: "Mute"
                        onClicked: Notifications.muteApp(row.entry.appKey)
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.leftMargin: 38
                visible: row.entry.progress >= 0
                implicitHeight: 4
                radius: 2
                color: Theme.hover

                Rectangle {
                    width: parent.width * Math.max(0, row.entry.progress) / 100
                    height: parent.height
                    radius: parent.radius
                    color: Theme.accent
                }
            }

            // Only while the app's notification lives (restored entries have none)
            RowLayout {
                id: actionsRow

                readonly property bool hovered: actionsHover.hovered

                Layout.fillWidth: true
                Layout.leftMargin: 38
                visible: row.entry.actions.length > 0
                spacing: 14

                HoverHandler {
                    id: actionsHover
                }

                Repeater {
                    model: row.entry.actions

                    TextAction {
                        required property var modelData

                        text: modelData.text
                        onClicked: Notifications.invoke(row.entry, modelData.identifier)
                    }
                }

                Item {
                    Layout.fillWidth: true
                }
            }
        }
    }

    spacing: 6

    Flickable {
        id: scroll

        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(contentHeight, Theme.panelMaxHeight - 2 * root.padding)
        clip: true
        contentHeight: list.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height

        ColumnLayout {
            id: list

            width: scroll.width
            spacing: 4

            ListRow {
                TitleBlock {
                    title: "Do not disturb"
                    subtitle: root.dndText()
                }

                ToggleSwitch {
                    checked: Notifications.dnd
                    onToggled: Notifications.setDnd(!Notifications.dnd, 0)
                }
            }

            RowLayout {
                Layout.leftMargin: 10
                spacing: 14

                TextAction {
                    text: "1 hour"
                    onClicked: Notifications.setDnd(true, 60)
                }

                TextAction {
                    text: "Until " + Settings.notifications.dnd.morning
                    onClicked: Notifications.setDndUntilMorning()
                }

                TextAction {
                    text: "Until turned off"
                    onClicked: Notifications.setDnd(true, 0)
                }
            }

            SectionLabel {
                Layout.leftMargin: 6
                Layout.topMargin: 6
                visible: Notifications.mutedApps.length > 0
                text: "MUTED"
            }

            Repeater {
                model: Notifications.mutedApps

                RowLayout {
                    id: mutedRow

                    required property string modelData

                    Layout.fillWidth: true
                    Layout.leftMargin: 10
                    Layout.rightMargin: 10

                    Label {
                        Layout.fillWidth: true
                        text: mutedRow.modelData
                        color: Theme.inkDim
                        font.pixelSize: Theme.smallFontSize
                        textFormat: Text.PlainText
                    }

                    TextAction {
                        text: "Unmute"
                        onClicked: Notifications.unmuteApp(mutedRow.modelData)
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 6
                Layout.rightMargin: 10
                Layout.topMargin: 6

                SectionLabel {
                    Layout.fillWidth: true
                    text: "NOTIFICATIONS"
                }

                TextAction {
                    visible: Notifications.history.length > 0
                    text: "Clear all"
                    onClicked: Notifications.clear()
                }
            }

            Label {
                Layout.leftMargin: 10
                visible: Notifications.history.length === 0
                text: "Nothing new"
                color: Theme.inkMuted
                font.pixelSize: Theme.smallFontSize
            }

            // Flat: newest first
            Repeater {
                model: root.grouped ? [] : Notifications.history

                EntryRow {
                    required property NotificationEntry modelData

                    entry: modelData
                    showApp: true
                }
            }

            // Grouped: a header per app, then its newest entry, or all of
            // them while the group is open
            Repeater {
                model: root.grouped ? root.groups : []

                ColumnLayout {
                    id: group

                    required property var modelData
                    readonly property bool open: root.openGroups[modelData.key] === true
                    readonly property int more: modelData.entries.length - 1

                    Layout.fillWidth: true
                    spacing: 2

                    ListRow {
                        onClicked: if (!muteGroup.hovered && !clearGroup.hovered)
                            root.toggleGroup(group.modelData.key)

                        NotificationIcon {
                            size: 18
                            icon: group.modelData.appIcon
                        }

                        Label {
                            Layout.fillWidth: true
                            text: group.modelData.appName + (group.more > 0 ? (group.open ? "" : ` · ${group.more} more`) : "")
                            font.weight: Font.DemiBold
                            textFormat: Text.PlainText
                        }

                        TextAction {
                            id: muteGroup

                            text: "Mute"
                            onClicked: Notifications.muteApp(group.modelData.key)
                        }

                        TextAction {
                            id: clearGroup

                            text: "Clear"
                            onClicked: Notifications.dismissGroup(group.modelData.key)
                        }
                    }

                    Repeater {
                        model: group.open ? group.modelData.entries : group.modelData.entries.slice(0, 1)

                        EntryRow {
                            required property NotificationEntry modelData

                            entry: modelData
                        }
                    }
                }
            }
        }
    }
}
