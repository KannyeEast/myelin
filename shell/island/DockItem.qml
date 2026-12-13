import QtQuick

import qs.theme
import qs.widgets

// One icon in the dock: a dockItemSize square that is its hit target and
// hover disc, the glyph in the middle; a left click opens or closes its
// state, other buttons do nothing. The disc shows at once on hover and fades
// out; the open one has no disc (the frame's tab around it is the highlight)
// and an accent glyph. Hovered, it names its state in the caption slot.
Item {
    id: root

    // An Icons property
    required property string path
    required property string mode
    // Its view's registry title, for the caption
    property string title: ""
    property color color: Theme.inkDim
    // Small count on the glyph, hidden at 0, 99+ at most
    property int count: 0
    // Counts up when the count should catch the eye: the badge pulses once
    property int pulses: 0

    readonly property bool open: IslandState.mode === mode
    // Its glyph's centre in the dock, for the tab (set by Dock)
    property real centreInDock: 0
    // The glyph's centre in this item: centring rounds the glyph to whole
    // px (anchors.alignWhenCentered), so it can sit half a px off the
    // item's centre
    readonly property real glyphCentre: glyph.x + glyph.width / 2

    // The hover disc; never on the open one
    readonly property bool discShown: !open && hover.hovered

    implicitWidth: Theme.dockItemSize
    implicitHeight: Theme.dockItemSize

    // In at once, out over quickDuration: started here, since a Behavior
    // would read a duration bound to discShown before it changes
    onDiscShownChanged: {
        discOut.stop();
        if (discShown)
            disc.opacity = 1;
        else
            discOut.start();
    }

    onPulsesChanged: if (Theme.pulseDuration > 0)
        pulse.restart()

    Rectangle {
        id: disc

        anchors.fill: parent
        radius: width / 2
        color: Theme.hover
        opacity: 0
    }

    NumberAnimation {
        id: discOut

        target: disc
        property: "opacity"
        to: 0
        duration: Theme.quickDuration
    }

    Icon {
        id: glyph

        anchors.centerIn: parent
        width: Theme.dockIconSize
        height: Theme.dockIconSize
        path: root.path
        color: root.open ? Theme.accentInk : root.color
    }

    // At the glyph's top right corner; its right edge stays put, so a wider
    // count ("99+") grows over its own glyph instead of into the next icon
    Rectangle {
        id: badgeDot

        visible: root.count > 0
        x: glyph.x + glyph.width + Theme.gap - width
        y: glyph.y - Theme.gapSmall
        width: Math.max(Theme.badgeSize, badge.implicitWidth + Theme.gapSmall)
        height: Theme.badgeSize
        radius: height / 2
        color: Theme.accent

        Label {
            id: badge

            anchors.centerIn: parent
            text: root.count > 99 ? "99+" : root.count
            color: Theme.inkOnAccent
            tabular: true
            font.pixelSize: Theme.badgeFontSize
            font.weight: Font.Bold
        }
    }

    // 1 -> 1.3 -> 1 over pulseDuration
    SequentialAnimation {
        id: pulse

        NumberAnimation {
            target: badgeDot
            property: "scale"
            to: 1.3
            duration: Theme.pulseDuration / 2
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: badgeDot
            property: "scale"
            to: 1
            duration: Theme.pulseDuration / 2
            easing.type: Easing.InOutCubic
        }
    }

    HoverHandler {
        id: hover
    }

    CaptionSource {
        hovered: hover.hovered
        icon: root.path
        name: root.title
    }

    TapHandler {
        property int pressSerial: -1

        // Released after a close (Escape) that came while it was held: nothing
        onPressedChanged: if (pressed)
            pressSerial = IslandState.closeSerial
        onTapped: if (pressSerial === IslandState.closeSerial)
            IslandState.togglePanel(root.mode)
    }
}
