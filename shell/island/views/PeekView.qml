import QtQuick
import QtQuick.Layouts

import qs.island
import qs.services
import qs.theme
import qs.widgets

// Peek: one row with only what changed (volume, brightness, the keyboard
// light, a notification),
// shown for a moment instead of the bar. A click opens the full state behind
// it; on a notification with actions it runs the default (else the first)
// action instead, one without actions opens the state its
// notifications.clickOpens rule names (else the history). A right-click
// dismisses.
IslandView {
    id: root

    readonly property string kind: IslandState.peekKind
    readonly property var info: IslandState.peekData
    readonly property bool muted: kind === "volume" && info.muted === true
    // Volume, brightness and the keyboard light: an icon, a level bar and
    // the percentage
    readonly property bool isLevel: kind === "volume" || kind === "brightness" || kind === "keyboard"
    // The notification on the peek; follows the app's updates while it shows,
    // null once it is gone
    readonly property NotificationEntry entry: kind === "notification" ? info.entry ?? null : null

    // Same strokes as the dock's icons; a struck-out speaker when muted, a
    // sun for brightness, a keyboard for its light
    readonly property var icons: ({
            volume: "M3 6.2v3.6h2.4L8.8 13V3L5.4 6.2H3z M11 5.6a3.4 3.4 0 0 1 0 4.8",
            muted: "M3 6.2v3.6h2.4L8.8 13V3L5.4 6.2H3z M11 6l3.5 4 M14.5 6L11 10",
            brightness: "M8 5.5a2.5 2.5 0 1 0 0 5a2.5 2.5 0 1 0 0-5z M8 1.5v1.6 M8 12.9v1.6 M1.5 8h1.6 M12.9 8h1.6 M3.4 3.4l1.1 1.1 M11.5 11.5l1.1 1.1 M3.4 12.6l1.1-1.1 M11.5 4.5l1.1-1.1",
            keyboard: "M2.5 4.5h11a1 1 0 0 1 1 1v5a1 1 0 0 1-1 1h-11a1 1 0 0 1-1-1v-5a1 1 0 0 1 1-1z M4.5 7h.4 M7.3 7h.4 M10.1 7h.4 M5.5 9.3h5"
        })

    function clicked(): void {
        if (kind === "notification" && Notifications.invoke(entry, ""))
            IslandState.closeWith("clicked");
        else
            IslandState.openPeekTarget(kind === "notification" ? Notifications.clickTarget(entry) : "");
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

        // Volume, brightness, keyboard light: a level bar, then the percentage
        Rectangle {
            Layout.fillWidth: true
            visible: root.isLevel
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
            visible: root.isLevel
            text: root.muted ? "Muted" : Math.round((root.info.level ?? 0) * 100) + "%"
            color: Theme.textDim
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
