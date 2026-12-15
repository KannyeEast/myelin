pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.controls
import qs.island
import qs.patterns
import qs.services
import qs.theme
import qs.widgets

import "History.js" as History

// Notifications: Do not disturb, the history and the muted apps. A small
// row on the right holds Clear all (one click, nothing asks first). The
// history goes critical first, then newest (History.js), grouped by app
// (notifications.history.group): a header with the app's icon and name, and
// with more than one entry " · n" and a chevron that opens the group; closed
// it shows its first entry. An entry: its picture or nothing (the app's icon
// is on the header), the summary on one line, two lines of the body, a
// progress bar with its percent, its age at the right. A critical one has a
// red edge. The pointer swaps an entry's age for ×, a header's chevron for
// Mute and Clear. While the app's notification lives an entry shows its
// actions; a click on it runs its "default" action, except on a link in its
// text (the buttons take their own clicks). Not grouped: one list, the app's
// name before each summary. The muted apps: one closed row at the bottom,
// opened it lists them with Unmute. Everything scrolls within the panel's
// height. Opening this view marks all as seen (NotificationSource).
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
    // The muted apps' list is open; closed each time the view opens
    property bool mutedOpen: false

    readonly property bool grouped: Settings.notifications.history.group
    // [{ key, appName, appIcon, entries }]
    readonly property var groups: History.groups(Notifications.history)

    onActiveChanged: {
        if (active)
            mutedOpen = false;
    }

    function toggleGroup(key: string): void {
        const open = Object.assign({}, openGroups);
        open[key] = !open[key];
        openGroups = open;
    }

    function toggleMuted(): void {
        mutedOpen = !mutedOpen;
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

    // An app's header: its icon and name; with more than one entry " · n"
    // and a chevron (right closed, down open), and a click opens or closes
    // the group. Under the pointer Mute and Clear take the chevron's place.
    component GroupHeader: Item {
        id: header

        required property var group
        readonly property int count: group.entries.length
        readonly property bool open: root.openGroups[group.key] === true
        // Its icon: the notifications' own, else the desktop entry's
        readonly property var app: Notifications.appInfo(group.key)

        Layout.fillWidth: true
        Layout.topMargin: Theme.gap
        implicitHeight: Theme.groupHeaderHeight

        HoverFill {
            radius: Theme.groupHeaderRadius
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
            anchors.rightMargin: Theme.gap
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

            Icon {
                visible: header.count > 1 && !hover.hovered
                implicitWidth: Theme.iconSmall
                implicitHeight: Theme.iconSmall
                path: header.open ? Icons.chevronDown : Icons.chevronRight
                color: Theme.inkMuted
            }

            Button {
                visible: hover.hovered
                text: "Mute"
                onClicked: Notifications.muteApp(header.group.key)
            }

            Button {
                visible: hover.hovered
                text: "Clear"
                onClicked: Notifications.dismissGroup(header.group.key)
            }
        }
    }

    // One notification. `showApp`: the app's name before the summary (no
    // header above it).
    component EntryRow: Item {
        id: row

        required property NotificationEntry entry
        property bool showApp: false

        Layout.fillWidth: true
        implicitHeight: content.implicitHeight + 2 * Theme.gapMedium

        HoverFill {
            radius: Theme.rowRadius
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

        // A critical one's edge, at the left
        Rectangle {
            visible: row.entry.critical
            y: Theme.criticalEdgeInset
            width: Theme.criticalEdge
            height: row.height - 2 * Theme.criticalEdgeInset
            radius: width / 2
            color: Theme.bad
        }

        RowLayout {
            id: content

            x: Theme.gapMedium
            y: Theme.gapMedium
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
                    maximumLineCount: 2
                    lineHeight: Theme.wrapLineHeight
                    onLinkActivated: link => Notifications.openLink(link)
                }

                Track {
                    Layout.fillWidth: true
                    Layout.topMargin: Theme.gap
                    visible: row.entry.progress >= 0
                    color: Theme.track
                    value: row.entry.progress / 100
                }

                // Only while the app's notification lives (restored entries
                // have none)
                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: Theme.gapMedium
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
            spacing: 0

            ColumnLayout {
                Layout.fillWidth: true
                Layout.bottomMargin: Theme.gapSmall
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
            }

            // The top row, on the right
            RowLayout {
                Layout.fillWidth: true
                Layout.rightMargin: Theme.gapSmall
                Layout.bottomMargin: Theme.gap
                spacing: Theme.gap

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
                model: root.grouped ? [] : History.order(Notifications.history)

                EntryRow {
                    required property NotificationEntry modelData

                    entry: modelData
                    showApp: true
                }
            }

            Repeater {
                model: root.grouped ? root.groups : []

                ColumnLayout {
                    id: appGroup

                    required property var modelData

                    Layout.fillWidth: true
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
                    implicitHeight: Theme.groupHeaderHeight

                    TapHandler {
                        onTapped: root.toggleMuted()
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Theme.gapMedium
                        anchors.rightMargin: Theme.gap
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
                            Layout.leftMargin: Theme.rowPadding
                            Layout.rightMargin: Theme.rowPadding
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
}
