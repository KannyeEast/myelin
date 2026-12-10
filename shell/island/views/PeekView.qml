import QtQuick
import QtQuick.Layouts

import qs.island
import qs.theme
import qs.widgets

// Peek: one row with only what changed (volume, a new track, a notification),
// shown for a moment instead of the bar. A click opens the full state behind it.
IslandView {
    id: root

    readonly property string kind: IslandState.peekKind
    readonly property var info: IslandState.peekData
    readonly property bool muted: kind === "volume" && info.muted === true

    // Same strokes as the dock's icons; a struck-out speaker when muted
    readonly property var icons: ({
            volume: "M3 6.2v3.6h2.4L8.8 13V3L5.4 6.2H3z M11 5.6a3.4 3.4 0 0 1 0 4.8",
            muted: "M3 6.2v3.6h2.4L8.8 13V3L5.4 6.2H3z M11 6l3.5 4 M14.5 6L11 10",
            media: "M6 12V3.5l7-1.5v8.5 M6 12a2 2 0 1 1-4 0a2 2 0 1 1 4 0z M13 10.5a2 2 0 1 1-4 0a2 2 0 1 1 4 0z",
            notification: "M4 11V7a4 4 0 0 1 8 0v4l1.4 1.4H2.6z M6.6 14a1.5 1.5 0 0 0 2.8 0"
        })

    implicitWidth: Theme.peekWidth
    implicitHeight: Theme.peekHeight
    radius: Theme.peekRadius

    TapHandler {
        onTapped: IslandState.openPeekTarget()
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Theme.peekPadding
        anchors.rightMargin: Theme.peekPadding
        spacing: 10

        Icon {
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

        // Track or notification: one line of text
        Label {
            Layout.fillWidth: true
            visible: root.kind !== "volume"
            text: root.kind === "media" ? (root.info.artist ? root.info.title + " · " + root.info.artist : root.info.title ?? "") : root.info.summary ?? ""
            font.pixelSize: Theme.smallFontSize
        }
    }
}
