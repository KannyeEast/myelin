import QtQuick
import QtQuick.Layouts

import qs.controls
import qs.theme
import qs.widgets

// A level: an icon, a slider and the value ("62%", or "Muted"), with an
// optional title (and a dimmer subtitle) above. With `toggles` the icon is
// a button that emits `toggled` (mute); else a plain icon. `animated`: a new
// value moves the slider's fill over a moment (a level peek's repeat keys).
ColumnLayout {
    id: root

    property string title: ""
    property string subtitle: ""
    // An Icons path
    property string icon: ""
    property bool toggles: false
    property string toggleName: ""
    property real value: 0
    property bool muted: false
    property bool animated: false
    property string valueText: muted ? "Muted" : Math.round(value * 100) + "%"

    signal moved(value: real)
    signal toggled

    Layout.fillWidth: true
    // Inset like an ItemRow's content, so it lines up with Section labels and
    // other rows; the bottom margin keeps the next row's title off the slider
    Layout.leftMargin: Theme.rowPadding
    Layout.rightMargin: Theme.rowPadding
    Layout.bottomMargin: Theme.rowGap
    spacing: Theme.gapTight

    Label {
        Layout.fillWidth: true
        visible: root.title !== ""
        text: root.title
        textFormat: Text.PlainText
        color: Theme.inkDim
        font.pixelSize: Theme.smallFontSize
    }

    Label {
        Layout.fillWidth: true
        visible: root.subtitle !== ""
        text: root.subtitle
        textFormat: Text.PlainText
        color: Theme.inkMuted
        font.pixelSize: Theme.smallFontSize
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Theme.rowPadding

        IconButton {
            visible: root.toggles
            icon: root.icon
            name: root.toggleName
            onClicked: root.toggled()
        }

        // The same box as the button, so plain and toggling rows line up
        Item {
            visible: !root.toggles && root.icon !== ""
            implicitWidth: Theme.iconButtonSize
            implicitHeight: Theme.iconButtonSize

            Icon {
                anchors.centerIn: parent
                width: Theme.iconMedium
                height: Theme.iconMedium
                path: root.icon !== "" ? root.icon : Icons.x
                color: root.muted ? Theme.inkMuted : Theme.inkDim
            }
        }

        Slider {
            Layout.fillWidth: true
            value: root.value
            muted: root.muted
            animated: root.animated
            onMoved: value => root.moved(value)
        }

        Label {
            Layout.preferredWidth: Math.max(implicitWidth, widest.advanceWidth)
            horizontalAlignment: Text.AlignRight
            text: root.valueText
            elide: Text.ElideNone
            color: Theme.inkDim
            tabular: true
            font.pixelSize: Theme.smallFontSize

            // The value's room doesn't change with it, so the slider holds
            // still (with tabular digits "100%" is narrower than "Muted")
            TextMetrics {
                id: widest

                font.family: Theme.font
                font.pixelSize: Theme.smallFontSize
                font.features: Theme.tabularDigits
                text: "Muted"
            }
        }
    }
}
