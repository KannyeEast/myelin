import QtQuick
import QtQuick.Layouts

import qs.theme
import qs.widgets

// What a list shows while it has nothing: one line, centred (inkDim), and
// optionally why under it (inkMuted). At least a row high.
Item {
    id: root

    property string text: ""
    property string reason: ""

    Layout.fillWidth: true
    implicitWidth: lines.implicitWidth
    implicitHeight: Math.max(Theme.rowHeight, lines.implicitHeight)

    ColumnLayout {
        id: lines

        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        spacing: Theme.gapTight

        Label {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: root.text
            textFormat: Text.PlainText
            color: Theme.inkDim
            font.pixelSize: Theme.smallFontSize
        }

        Label {
            Layout.fillWidth: true
            visible: root.reason !== ""
            horizontalAlignment: Text.AlignHCenter
            text: root.reason
            textFormat: Text.PlainText
            color: Theme.inkMuted
            font.pixelSize: Theme.smallFontSize
        }
    }
}
