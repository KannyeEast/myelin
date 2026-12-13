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
// action instead (peek.click "action"), one without actions (or with
// peek.click "panel") opens the state its notifications.clickOpens rule names
// (else the history). A right-click dismisses. It hangs from the top edge
// like the rest notch.
IslandView {
    id: root

    attached: true

    readonly property string kind: IslandState.peekKind
    readonly property var info: IslandState.peekData
    readonly property bool muted: kind === "volume" && info.muted === true
    // Volume, brightness and the keyboard light: an icon, a level bar and
    // the percentage
    readonly property bool isLevel: kind === "volume" || kind === "brightness" || kind === "keyboard"
    // The notification on the peek; follows the app's updates while it shows,
    // null once it is gone
    readonly property NotificationEntry entry: kind === "notification" ? info.entry ?? null : null
    // Left and right of the row
    readonly property int padding: kind === "notification" ? Theme.notificationPeekPadding : Theme.peekPadding

    // The dock's speaker, with an x when muted; a sun for brightness, a
    // keyboard for its light
    readonly property var icons: ({
            volume: Icons.volume2,
            muted: Icons.volumeX,
            brightness: Icons.sun,
            keyboard: Icons.keyboard
        })

    function clicked(): void {
        if (kind === "notification" && Settings.peek.click === "action" && Notifications.invoke(entry, ""))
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
        anchors.leftMargin: root.padding
        anchors.rightMargin: root.padding
        spacing: Theme.rowPadding

        Icon {
            visible: root.kind !== "notification"
            path: root.icons[root.muted ? "muted" : root.kind] ?? ""
            color: root.muted ? Theme.inkMuted : Theme.inkDim
        }

        // Volume, brightness, keyboard light: a level bar, then the percentage
        Rectangle {
            Layout.fillWidth: true
            visible: root.isLevel
            implicitHeight: Theme.trackHeight
            radius: Theme.trackRadius
            color: Theme.hover

            Rectangle {
                width: parent.width * Math.min(1, root.info.level ?? 0)
                height: parent.height
                radius: parent.radius
                color: root.muted ? Theme.inkMuted : Theme.accent
            }
        }

        Label {
            visible: root.isLevel
            text: root.muted ? "Muted" : Math.round((root.info.level ?? 0) * 100) + "%"
            color: Theme.inkDim
            tabular: true
            font.pixelSize: Theme.smallFontSize
        }

        // Notification: picture, app and summary, one line of the body,
        // progress
        NotificationIcon {
            visible: root.kind === "notification"
            size: Theme.peekIconSize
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
                color: root.entry?.critical ? Theme.bad : Theme.ink
                font.pixelSize: Theme.smallFontSize
                font.weight: Font.DemiBold
                textFormat: Text.PlainText
            }

            Label {
                Layout.fillWidth: true
                visible: text !== ""
                text: root.entry ? Notifications.plainText(root.entry.body) : ""
                color: Theme.inkDim
                font.pixelSize: Theme.tinyFontSize
                textFormat: Text.PlainText
            }
        }

        Rectangle {
            visible: root.kind === "notification" && (root.entry?.progress ?? -1) >= 0
            implicitWidth: Theme.peekProgressWidth
            implicitHeight: Theme.trackHeight
            radius: Theme.trackRadius
            color: Theme.hover

            Rectangle {
                width: parent.width * (root.entry?.progress ?? 0) / 100
                height: parent.height
                radius: parent.radius
                color: Theme.accent
            }
        }
    }
}
