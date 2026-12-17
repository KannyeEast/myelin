import QtQuick
import Quickshell.Widgets

import qs.island
import qs.theme
import qs.widgets

// The caption slot (Caption): icon, name (ink) and " · detail" (dim) at
// the bar's font size, centred in `room` and elided to it (the detail
// first, then the name). Shown while `shown`, cross-fading.
Item {
    id: caption

    // The room between the side zones (BarView)
    property real room: 0
    property bool shown: false

    // Tray icons are images; everything else is an Icons path
    readonly property bool image: /^(image|file|qrc|https?):|^\//.test(Caption.icon)
    readonly property real iconRoom: Caption.icon === "" ? 0 : Theme.iconSize + Theme.gap

    width: room
    opacity: shown ? 1 : 0
    visible: opacity > 0

    Behavior on opacity {
        NumberAnimation {
            duration: Theme.captionFade
            easing.type: Easing.Linear
        }
    }

    // The width it draws, for the synth's mask (one bar: one Binding)
    Binding {
        target: Caption
        property: "contentWidth"
        value: captionRow.width
    }

    Row {
        id: captionRow

        anchors.centerIn: parent

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            visible: Caption.icon !== "" && !caption.image
            path: caption.image ? "" : Caption.icon
        }

        IconImage {
            anchors.verticalCenter: parent.verticalCenter
            visible: Caption.icon !== "" && caption.image
            implicitSize: Theme.iconSize
            source: caption.image ? Caption.icon : ""
            asynchronous: true
        }

        Item {
            visible: Caption.icon !== ""
            width: Theme.gap
            height: 1
        }

        Label {
            id: captionName

            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(Math.ceil(implicitWidth), caption.room - caption.iconRoom)
            // App titles, tooltips and workspace names come from outside:
            // never render them as markup
            textFormat: Text.PlainText
            text: Caption.name
        }

        Label {
            anchors.verticalCenter: parent.verticalCenter
            visible: Caption.detail !== "" && width > 0
            width: Math.max(0, Math.min(Math.ceil(implicitWidth), caption.room - caption.iconRoom - captionName.width))
            textFormat: Text.PlainText
            text: " · " + Caption.detail
            color: Theme.inkDim
        }
    }
}
