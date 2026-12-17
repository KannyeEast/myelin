import QtQuick
import QtQuick.Layouts

import qs.theme

// A title with a smaller line under it (none while it is empty; in
// `subtitleColor`); takes the free width in a row.
ColumnLayout {
    id: root

    required property string title
    required property string subtitle
    property int titleSize: Theme.fontSize
    property color subtitleColor: Theme.inkDim

    Layout.fillWidth: true
    spacing: Theme.gapTight

    Label {
        Layout.fillWidth: true
        text: root.title
        font.pixelSize: root.titleSize
        font.weight: Font.DemiBold
    }

    Label {
        Layout.fillWidth: true
        visible: text !== ""
        text: root.subtitle
        color: root.subtitleColor
        font.pixelSize: Theme.smallFontSize
    }
}
