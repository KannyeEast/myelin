import QtQuick

import qs.theme

// A level from 0 to 1: a thin track, filled in the accent (inkMuted while
// `muted`). The whole height is the drag target: a press or a drag anywhere
// on it emits `moved(value)`. The wheel moves it by `step`, but only while
// the pointer is on the track (Theme.hitMargin around it): elsewhere the wheel goes on
// to a list that scrolls. A value above 1 (boosted by another mixer) fills
// the track; the wheel doesn't push it further up.
Item {
    id: root

    property real value: 0
    property real step: 0.05
    property bool muted: false

    // Wheel angle not yet turned into steps (touchpads send small ones)
    property real wheelRest: 0

    signal moved(value: real)

    function moveTo(x: real): void {
        moved(Math.max(0, Math.min(1, x / width)));
    }

    function wheel(event: var): void {
        const nearTrack = Math.abs(event.y - height / 2) <= track.height / 2 + Theme.hitMargin;
        if (!nearTrack) {
            event.accepted = false;
            return;
        }
        wheelRest += event.angleDelta.y;
        const steps = wheelRest > 0 ? Math.floor(wheelRest / 120) : Math.ceil(wheelRest / 120);
        wheelRest -= steps * 120;
        if (steps === 0 || steps > 0 && value >= 1)
            return;
        const next = Math.round((Math.min(1, value) + steps * step) / step) * step;
        moved(Math.max(0, Math.min(1, next)));
    }

    implicitWidth: Theme.sliderWidth
    implicitHeight: Theme.sliderHeight

    Accessible.role: Accessible.Slider

    Rectangle {
        id: track

        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: Theme.trackHeight
        radius: Theme.trackRadius
        color: Theme.hairline

        Rectangle {
            width: parent.width * Math.max(0, Math.min(1, root.value))
            height: parent.height
            radius: Theme.trackRadius
            color: root.muted ? Theme.inkMuted : Theme.accent
        }
    }

    // A press grabs the pointer, so nothing under the slider sees it
    MouseArea {
        anchors.fill: parent
        preventStealing: true
        onPressed: mouse => root.moveTo(mouse.x)
        onPositionChanged: mouse => root.moveTo(mouse.x)
        onWheel: wheel => root.wheel(wheel)
    }
}
