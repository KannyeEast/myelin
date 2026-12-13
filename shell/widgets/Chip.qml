import QtQuick

import qs.theme

// A small pill with a count or a word, e.g. "+3": the bar's folded tray
// icons, the peeks waiting behind a notification peek. `lit`: brighter (the
// pointer is on it).
Rectangle {
    id: root

    property string text
    property bool lit: false

    implicitWidth: Math.ceil(label.implicitWidth) + 2 * Theme.chipPadding
    implicitHeight: Theme.chipHeight
    radius: height / 2
    color: lit ? Theme.fill : Theme.fillSubtle

    Label {
        id: label

        anchors.centerIn: parent
        text: root.text
        color: root.lit ? Theme.ink : Theme.inkDim
        tabular: true
        font.pixelSize: Theme.tinyFontSize
    }
}
