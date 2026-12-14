import QtQuick

import qs.theme

// A small pill with a count or a word, e.g. "+3": the bar's folded tray
// icons, the peeks waiting behind a notification peek, the app whose actions
// the launcher lists (with `icon`, an Icons path before the text: a back
// chevron). `lit`: brighter (the pointer is on it).
Rectangle {
    id: root

    property string text
    property string icon: ""
    property bool lit: false

    // With an icon: a small gap, the icon, the text and the padding
    implicitWidth: Math.ceil(label.implicitWidth) + Theme.pillPadding + (icon !== "" ? Theme.gapSmall + glyph.width + Theme.gapTight : Theme.pillPadding)
    implicitHeight: Theme.pillHeight
    radius: height / 2
    color: lit ? Theme.fill : Theme.fillSubtle

    Icon {
        id: glyph

        anchors.left: parent.left
        anchors.leftMargin: Theme.gapSmall
        anchors.verticalCenter: parent.verticalCenter
        width: Theme.iconSmall
        height: Theme.iconSmall
        visible: root.icon !== ""
        path: root.icon
        color: label.color
    }

    Label {
        id: label

        anchors.horizontalCenter: root.icon !== "" ? undefined : parent.horizontalCenter
        anchors.left: root.icon !== "" ? glyph.right : undefined
        anchors.leftMargin: root.icon !== "" ? Theme.gapTight : 0
        anchors.verticalCenter: parent.verticalCenter
        text: root.text
        color: root.lit ? Theme.ink : Theme.inkDim
        tabular: true
        font.pixelSize: Theme.tinyFontSize
    }
}
