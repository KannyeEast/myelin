import QtQuick
import QtQuick.Layouts

import qs.theme
import qs.widgets

// An action as an icon over its label, without a frame (Power's actions):
// the hover fill shows it can be clicked, a click emits `clicked`. Grabs the
// press (WithinBounds) like the other controls. Tiles in a row share its
// width evenly, whatever their labels. `lit` (a toggle that is on): the
// accent's fill under an accent glyph and label; the pointer on it shows the
// selection fill in its place. `holding` (a hold that runs it, the view
// times it): a ring around the glyph fills to `progress` (0 to 1), glyph and
// label in the accent ink over the hover fill. `armed` (a second click runs
// it): glyph and label in bad. The view sets the label (`text`) for both.
// Keyboard focus (a view gives it) shows the focus ring until the pointer
// clicks the tile; keyUsed() shows it again.
Rectangle {
    id: root

    property string text
    // An Icons path
    required property string icon
    // A toggle (lit while on)
    property bool checkable: false
    property bool lit: false
    property bool holding: false
    property real progress: 0
    property bool armed: false
    // The pointer is on it (a view's caption)
    readonly property alias hovered: hover.hovered
    // The pointer holds it down; false once it leaves the tile
    readonly property alias pressed: tap.pressed
    // Its glyph's and label's colour
    readonly property color ink: armed ? Theme.bad : lit || holding ? Theme.accentInk : hover.hovered ? Theme.ink : Theme.inkDim

    function keyUsed(): void {
        ring.keyUsed();
    }

    signal clicked

    Layout.fillWidth: true
    Layout.preferredWidth: 1
    implicitWidth: Math.max(label.implicitWidth, Theme.tileIconSize) + 2 * Theme.rowPadding
    implicitHeight: Theme.tileHeight
    radius: Theme.rowRadius
    color: "transparent"
    opacity: enabled ? 1 : Theme.disabledOpacity

    Accessible.role: Accessible.Button
    Accessible.name: text
    Accessible.checkable: root.checkable
    Accessible.checked: lit

    HoverFill {
        radius: root.radius
        color: Theme.accentLit
        shown: root.lit && !hover.hovered && !tap.pressed
    }

    HoverFill {
        radius: root.radius
        color: tap.pressed || root.lit ? Theme.selection : Theme.hover
        shown: hover.hovered || tap.pressed || root.holding
    }

    FocusRing {
        id: ring

        cornerRadius: root.radius
    }

    HoverHandler {
        id: hover
    }

    TapHandler {
        id: tap

        gesturePolicy: TapHandler.WithinBounds
        onTapped: {
            ring.pointerUsed();
            root.clicked();
        }
    }

    ColumnLayout {
        id: column

        anchors.centerIn: parent
        spacing: Theme.gap

        Icon {
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: Theme.tileIconSize
            implicitHeight: Theme.tileIconSize
            path: root.icon
            color: root.ink

            // The hold ring: a track and the accent's arc from the top,
            // clockwise. Around the glyph, outside the layout: the label
            // stays where it is.
            Canvas {
                id: holdRing

                anchors.centerIn: parent
                width: Theme.holdRingSize
                height: Theme.holdRingSize
                visible: root.holding

                onPaint: {
                    const ctx = getContext("2d");
                    ctx.reset();
                    const w = Theme.holdRingWidth;
                    const c = width / 2;
                    const r = c - w / 2;
                    ctx.lineWidth = w;
                    ctx.beginPath();
                    ctx.arc(c, c, r, 0, 2 * Math.PI);
                    ctx.strokeStyle = Theme.track;
                    ctx.stroke();
                    if (root.progress > 0) {
                        ctx.beginPath();
                        ctx.arc(c, c, r, -Math.PI / 2, -Math.PI / 2 + 2 * Math.PI * Math.min(1, root.progress));
                        ctx.lineCap = "round";
                        ctx.strokeStyle = Theme.accentInk;
                        ctx.stroke();
                    }
                }

                // Repaints on anything the drawing reads
                readonly property var drawn: [root.progress, root.holding, Theme.track, Theme.accentInk, Theme.holdRingWidth, width]
                onDrawnChanged: requestPaint()
            }
        }

        Label {
            id: label

            Layout.alignment: Qt.AlignHCenter
            text: root.text
            elide: Text.ElideNone
            color: root.ink
            font.pixelSize: Theme.smallFontSize
        }
    }
}
