pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.controls
import qs.island
import qs.patterns
import qs.services
import qs.theme
import qs.widgets

// Notifications: Do not disturb, muted apps and the history, grouped by app
// (notifications.history.group). A group shows its newest entry until opened.
// An entry shows its text, age, progress and, while the app's notification
// lives, its actions; a click on it runs its "default" action. Everything
// scrolls within the panel's height. Opening this view marks all as seen
// (NotificationSource).
PanelView {
    id: root

    // The dock's bell: the unread count (dock.badges), pulsing once for each
    // notification that arrives while the bar or a panel is open
    dockLive: ({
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

    // One notification: picture, text, age, progress, actions; dismiss and
    // (outside groups) mute show under the pointer. A click on it runs its
    // "default" action, except on a link in its text (the buttons take
    // their own clicks).
    component EntryRow: Rectangle {
        id: row

        required property NotificationEntry entry
        // Shows the app's name and a mute action (no group header above)
        property bool showApp: false

        Layout.fillWidth: true
        implicitHeight: content.implicitHeight + 2 * Theme.gapMedium
        radius: Theme.rowRadius
        color: "transparent"

        HoverFill {
            radius: row.radius
            color: Theme.hover
            shown: hover.hovered
        }

        HoverHandler {
            id: hover
        }

        TapHandler {
            onTapped: if (body.hoveredLink === "")
                Notifications.invoke(row.entry, "default")
        }

        ColumnLayout {
            id: content

            x: Theme.rowPadding
            y: Theme.gapMedium
            width: row.width - 2 * Theme.rowPadding
            spacing: Theme.gapSmall

            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.rowPadding

                NotificationIcon {
                    Layout.alignment: Qt.AlignTop
                    size: Theme.notificationIconSize
                    image: row.entry.image
                    icon: row.entry.appIcon
                    app: row.entry.appName
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Theme.gapTight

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
                        linkColor: Theme.accentInk
                        color: Theme.inkDim
                        font.pixelSize: Theme.smallFontSize
                        wrapMode: Text.Wrap
                        maximumLineCount: 4
                        onLinkActivated: link => Notifications.openLink(link)
                    }
                }

                ColumnLayout {
                    Layout.alignment: Qt.AlignTop
                    spacing: Theme.gapSmall

                    Label {
                        Layout.alignment: Qt.AlignRight
                        text: root.age(row.entry.time)
                        color: Theme.inkMuted
                        tabular: true
                        font.pixelSize: Theme.tinyFontSize
                    }

                    // Keep their room while hidden, so the row doesn't
                    // change height under the pointer
                    RowLayout {
                        Layout.alignment: Qt.AlignRight
                        opacity: hover.hovered ? 1 : 0
                        enabled: hover.hovered
                        spacing: Theme.gap

                        Button {
                            visible: row.showApp
                            text: "Mute"
                            onClicked: Notifications.muteApp(row.entry.appKey)
                        }

                        IconButton {
                            icon: Icons.x
                            name: "Dismiss"
                            onClicked: Notifications.dismiss(row.entry)
                        }
                    }
                }
            }

            Track {
                Layout.fillWidth: true
                // Under the text, past the picture
                Layout.leftMargin: Theme.notificationIconSize + Theme.rowPadding
                visible: row.entry.progress >= 0
                color: Theme.hover
                value: row.entry.progress / 100
            }

            // Only while the app's notification lives (restored entries have none)
            RowLayout {
                Layout.fillWidth: true
                // Under the text, past the picture
                Layout.leftMargin: Theme.notificationIconSize + Theme.rowPadding
                visible: row.entry.actions.length > 0
                spacing: Theme.gap

                Repeater {
                    model: row.entry.actions

                    Button {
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

    spacing: Theme.gap

    Flickable {
        id: scroll

        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(contentHeight, Theme.panelMaxHeight - 2 * root.padding)
        clip: true
        contentHeight: list.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height

        ScrollFade {
            flick: scroll
        }

        ColumnLayout {
            id: list

            width: scroll.width
            spacing: Theme.gapSmall

            ItemRow {
                title: "Do not disturb"
                subtitle: root.dndText()

                trailing: Switch {
                    name: "Do not disturb"
                    checked: Notifications.dnd
                    onToggled: Notifications.setDnd(!Notifications.dnd, 0)
                }
            }

            RowLayout {
                Layout.leftMargin: Theme.rowPadding
                spacing: Theme.gap

                Button {
                    text: "1 hour"
                    onClicked: Notifications.setDnd(true, 60)
                }

                Button {
                    text: "Until " + Settings.notifications.dnd.morning
                    onClicked: Notifications.setDndUntilMorning()
                }

                Button {
                    text: "Until turned off"
                    onClicked: Notifications.setDnd(true, 0)
                }
            }

            Section {
                visible: Notifications.mutedApps.length > 0
                title: "Muted"
            }

            Repeater {
                model: Notifications.mutedApps

                ItemRow {
                    id: mutedRow

                    required property string modelData

                    title: modelData

                    trailing: Button {
                        text: "Unmute"
                        onClicked: Notifications.unmuteApp(mutedRow.modelData)
                    }
                }
            }

            // "Clear all" takes one click (nothing asks first)
            Section {
                title: "Notifications"

                trailing: Button {
                    visible: Notifications.history.length > 0
                    text: "Clear all"
                    onClicked: Notifications.clear()
                }
            }

            EmptyState {
                visible: Notifications.history.length === 0
                text: "Nothing new"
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
                    spacing: Theme.gapTight

                    ItemRow {
                        title: group.modelData.appName + (group.more > 0 ? (group.open ? "" : ` · ${group.more} more`) : "")
                        onClicked: root.toggleGroup(group.modelData.key)

                        lead: NotificationIcon {
                            size: Theme.groupIconSize
                            icon: group.modelData.appIcon
                            app: group.modelData.appName
                        }

                        actions: [
                            Button {
                                text: "Mute"
                                onClicked: Notifications.muteApp(group.modelData.key)
                            },
                            Button {
                                text: "Clear"
                                onClicked: Notifications.dismissGroup(group.modelData.key)
                            }
                        ]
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
