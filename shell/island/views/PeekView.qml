import QtQuick
import QtQuick.Layouts

import qs.island
import qs.services
import qs.theme
import qs.widgets

// Peek: one row with only what changed (volume, a new track, a notification),
// shown for a moment instead of the bar. A click opens the full state behind
// it; on a notification with actions it runs the default (else the first)
// action instead. A right-click dismisses.
IslandView {
    id: root

    readonly property string kind: IslandState.peekKind
    readonly property var info: IslandState.peekData
    readonly property bool muted: kind === "volume" && info.muted === true
    // The notification on the peek; follows the app's updates while it shows,
    // null once it is gone
    readonly property NotificationEntry entry: kind === "notification" ? info.entry ?? null : null

    // Same strokes as the dock's icons; a struck-out speaker when muted
    readonly property var icons: ({
            volume: "M3 6.2v3.6h2.4L8.8 13V3L5.4 6.2H3z M11 5.6a3.4 3.4 0 0 1 0 4.8",
            muted: "M3 6.2v3.6h2.4L8.8 13V3L5.4 6.2H3z M11 6l3.5 4 M14.5 6L11 10",
            media: "M6 12V3.5l7-1.5v8.5 M6 12a2 2 0 1 1-4 0a2 2 0 1 1 4 0z M13 10.5a2 2 0 1 1-4 0a2 2 0 1 1 4 0z"
        })

    function clicked(): void {
        if (kind === "notification" && Notifications.invoke(entry, ""))
            IslandState.closeWith("clicked");
        else
            IslandState.openPeekTarget();
    }

    function rightClicked(): void {
        if (kind === "notification")
            Notifications.dismiss(entry);
        IslandState.closeWith("dismissed");
    }

    implicitWidth: kind === "notification" ? Theme.notificationPeekWidth : Theme.peekWidth
    implicitHeight: kind === "notification" ? Theme.notificationPeekHeight : Theme.peekHeight
    radius: kind === "notification" ? Theme.notificationPeekRadius : Theme.peekRadius

    TapHandler {
        onTapped: root.clicked()
    }

    TapHandler {
        acceptedButtons: Qt.RightButton
        onTapped: root.rightClicked()
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Theme.peekPadding
        anchors.rightMargin: Theme.peekPadding
        spacing: 10

        Icon {
            visible: root.kind !== "notification"
            path: root.icons[root.muted ? "muted" : root.kind] ?? ""
            color: root.muted ? Theme.textMuted : Theme.textDim
        }

        // Volume: a level bar, then the percentage
        Rectangle {
            Layout.fillWidth: true
            visible: root.kind === "volume"
            implicitHeight: 4
            radius: 2
            color: Theme.rowHover

            Rectangle {
                width: parent.width * Math.min(1, root.info.level ?? 0)
                height: parent.height
                radius: parent.radius
                color: root.muted ? Theme.textMuted : Theme.accent
            }
        }

        Label {
            visible: root.kind === "volume"
            text: root.muted ? "Muted" : Math.round((root.info.level ?? 0) * 100) + "%"
            color: Theme.textDim
            font.pixelSize: Theme.smallFontSize
        }

        // Track: one line of text
        Label {
            Layout.fillWidth: true
            visible: root.kind === "media"
            text: root.info.artist ? root.info.title + " · " + root.info.artist : root.info.title ?? ""
            font.pixelSize: Theme.smallFontSize
        }

        // Notification: picture, app and summary, one line of the body,
        // progress
        NotificationIcon {
            visible: root.kind === "notification"
            size: 24
            image: root.entry?.image ?? ""
            icon: root.entry?.appIcon ?? ""
        }

        ColumnLayout {
            Layout.fillWidth: true
            visible: root.kind === "notification"
            spacing: 1

            Label {
                Layout.fillWidth: true
                text: root.entry ? (root.entry.appName !== "" ? root.entry.appName + " · " : "") + root.entry.summary : ""
                color: root.entry?.critical ? Theme.bad : Theme.text
                font.pixelSize: Theme.smallFontSize
                font.weight: Font.DemiBold
                textFormat: Text.PlainText
            }

            Label {
                Layout.fillWidth: true
                visible: text !== ""
                text: root.entry ? Notifications.plainText(root.entry.body) : ""
                color: Theme.textDim
                font.pixelSize: Theme.tinyFontSize
                textFormat: Text.PlainText
            }
        }

        Rectangle {
            visible: root.kind === "notification" && (root.entry?.progress ?? -1) >= 0
            implicitWidth: 56
            implicitHeight: 4
            radius: 2
            color: Theme.rowHover

            Rectangle {
                width: parent.width * (root.entry?.progress ?? 0) / 100
                height: parent.height
                radius: parent.radius
                color: Theme.accent
            }
        }
    }
}
