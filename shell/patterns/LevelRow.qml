import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets

import qs.controls
import qs.lib
import qs.theme
import qs.widgets

// A level: an icon, a slider and the value ("62%", or "Muted"), with an
// optional title (and a dimmer subtitle) above. With `toggles` the icon is
// a button that emits `toggled` (mute); else a plain icon. `picture` (an
// image source: an app's icon), else `glyph` (an Icons path), stands in the
// icon's place, dimmed while `muted`; with `toggles` as well the lead
// stays in front and the button sits right before the slider (after an
// inline title), always shown. `to`, `tick` and `step` go to the slider (a
// level that can pass 100 %, its mark at 100 %; the wheel's and the Left
// and Right keys' step). `iconsShown` false hides the icon,
// picture or button (a row cut by its list's edge past its middle: the
// software renderer draws icons past a list's clip).
// `animated`: a new value moves the slider's fill over a moment (a level
// peek's repeat keys).
// `titleInline`: the title sits between the icon and the slider (a named
// row of a list: Theme.levelTitleShare of the row, so the sliders line up),
// and the subtitle under the slider, from the title's edge.
// `steps`: a level with a few steps only (a keyboard light), their names
// from the lowest up: a segmented control in place of the slider and the
// value; a pick emits `moved` with its step's level (index / (count - 1)).
// With `text` a line of text takes the slider's place, valueText then says
// what goes with it (a status peek: "WH-1000XM4", "now playing here").
// `control`: the slider or the steps (null with `text`), for a view that
// moves the keyboard focus between rows.
ColumnLayout {
    id: root

    property string title: ""
    property string subtitle: ""
    property bool titleInline: false
    // An Icons path
    property string icon: ""
    property string picture: ""
    property string glyph: ""
    property bool iconsShown: true
    property bool toggles: false
    property string toggleName: ""
    property real value: 0
    property real to: 1
    property bool tick: false
    property bool muted: false
    property bool animated: false
    property var steps: []
    property string valueText: muted ? "Muted" : Format.percent(value)
    property string text: ""
    property alias step: slider.step

    readonly property bool stepped: steps.length > 1
    readonly property Item control: text !== "" ? null : stepped ? segmented : slider
    readonly property bool hasLead: picture !== "" || glyph !== ""

    signal moved(value: real)
    signal toggled

    // Title, subtitle: small, dim, elided
    component Line: Label {
        Layout.fillWidth: true
        textFormat: Text.PlainText
        font.pixelSize: Theme.smallFontSize
    }

    Layout.fillWidth: true
    // Inset like an ItemRow's content, so it lines up with Section labels and
    // other rows; the bottom margin keeps the next row's title off the slider
    Layout.leftMargin: Theme.rowPadding
    Layout.rightMargin: Theme.rowPadding
    Layout.bottomMargin: Theme.rowGap
    spacing: Theme.gapTight

    Line {
        visible: root.title !== "" && !root.titleInline
        text: root.title
        color: Theme.inkDim
    }

    Line {
        visible: root.subtitle !== "" && !root.titleInline
        text: root.subtitle
        color: Theme.inkMuted
    }

    RowLayout {
        id: row

        Layout.fillWidth: true
        spacing: Theme.rowPadding

        // The same box as the button, so plain and toggling rows line up
        Item {
            id: iconBox

            visible: root.hasLead || root.icon !== "" && !root.toggles
            opacity: root.iconsShown ? 1 : 0
            implicitWidth: Theme.iconButtonSize
            implicitHeight: Theme.iconButtonSize

            IconImage {
                anchors.centerIn: parent
                visible: root.picture !== ""
                implicitSize: Theme.rowIconSize
                source: root.picture
                asynchronous: true
                opacity: root.muted ? Theme.disabledOpacity : 1
            }

            Icon {
                anchors.centerIn: parent
                visible: root.picture === ""
                width: Theme.iconMedium
                height: Theme.iconMedium
                path: root.glyph || root.icon || Icons.x
                color: root.muted ? Theme.inkMuted : Theme.inkDim
            }
        }

        // Beside a slider its share of what the icon, the button and the
        // value leave; beside steps all that they leave. A hidden row isn't
        // sized by its layout (its width is its implicit width), so it takes
        // none: the share of its own width would loop
        Label {
            Layout.fillWidth: root.stepped
            Layout.preferredWidth: root.stepped || !root.visible ? -1 :Math.max(0, root.width - (iconBox.visible ? Theme.iconButtonSize + row.spacing : 0) - (button.visible ? Theme.iconButtonSize + row.spacing : 0) - valueLabel.Layout.preferredWidth - 2 * row.spacing) * Theme.levelTitleShare
            visible: root.titleInline && root.title !== ""
            text: root.title
            textFormat: Text.PlainText
            color: root.muted ? Theme.inkMuted : Theme.ink
        }

        // Mute: right before the slider, after the lead and the inline title
        // where there are any (first, in the icon's place, in a row with
        // neither)
        IconButton {
            id: button

            visible: root.toggles
            opacity: root.iconsShown ? 1 : 0
            icon: root.icon
            name: root.toggleName
            onClicked: root.toggled()
        }

        Label {
            id: line

            Layout.fillWidth: true
            visible: root.text !== ""
            text: root.text
            textFormat: Text.PlainText
            font.pixelSize: Theme.smallFontSize
        }

        Slider {
            id: slider

            Layout.fillWidth: true
            visible: root.text === "" && !root.stepped
            value: root.value
            to: root.to
            tick: root.tick
            muted: root.muted
            animated: root.animated
            onMoved: value => root.moved(value)
        }

        Segmented {
            id: segmented

            visible: root.stepped
            model: root.steps
            current: Math.round(Math.max(0, Math.min(1, root.value)) * (root.steps.length - 1))
            onPicked: index => root.moved(index / (root.steps.length - 1))
        }

        // With `text` it takes what the text and the icon leave, at least
        // half the row, and elides past it
        Label {
            id: valueLabel

            Layout.preferredWidth: Math.max(implicitWidth, widest.advanceWidth)
            Layout.maximumWidth: root.text !== "" ? Math.max(row.width / 2, row.width - Math.ceil(line.implicitWidth) - Theme.iconButtonSize - 2 * row.spacing) : Infinity
            visible: !root.stepped
            horizontalAlignment: Text.AlignRight
            text: root.valueText
            elide: root.text !== "" ? Text.ElideRight : Text.ElideNone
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

    Line {
        Layout.leftMargin: iconBox.visible ? Theme.iconButtonSize + row.spacing : 0
        visible: root.subtitle !== "" && root.titleInline
        text: root.subtitle
        color: Theme.inkMuted
    }
}
