import QtQuick

import qs.theme
import qs.widgets

// A level from 0 to `to` (1 unless the level can go past 100 %, e.g. a
// volume boost): a thin track, filled in the accent (inkMuted while `muted`),
// with a mark at 1 when `tick` is set and `to` passes it. The whole height is
// the drag target: a press or a drag anywhere on it emits `moved(value)` in
// whole percents (0.01). The wheel and the Left and Right keys move it by
// `step` (to a multiple of it); the wheel only while the pointer is on the
// track (Theme.hitMargin around it): elsewhere it goes on to a list that
// scrolls. A value above `to` (boosted by another mixer) fills the track;
// the wheel and the keys don't push it further up. The keys work while the
// slider has the keyboard focus (a view gives it, e.g. on Up and Down); the
// focus ring shows then, and hides again once the pointer moves the slider.
// `animated`: a value set from outside moves the fill over a moment (Track).
Item {
    id: root

    property real value: 0
    property real to: 1
    property bool tick: false
    property real step: 0.05
    property bool muted: false
    property bool animated: false

    // Wheel angle not yet turned into steps (touchpads send small ones)
    property real wheelRest: 0

    signal moved(value: real)

    // In whole percents, within 0..to
    function snapped(v: real): real {
        return Math.max(0, Math.min(to, Math.round(v * 100) / 100));
    }

    function moveTo(x: real): void {
        ring.pointerUsed();
        moved(snapped(x / width * to));
    }

    // `steps` times `step` up (or down), landing on a multiple of `step`;
    // nothing past `to`, nothing up from a value already there
    function stepBy(steps: int): void {
        if (steps === 0 || steps > 0 && value >= to)
            return;
        moved(snapped(Math.round((Math.min(to, value) + steps * step) / step) * step));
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
        ring.pointerUsed();
        stepBy(steps);
    }

    implicitWidth: Theme.sliderWidth
    implicitHeight: Theme.sliderHeight

    Accessible.role: Accessible.Slider

    Keys.onLeftPressed: {
        ring.keyUsed();
        stepBy(-1);
    }
    Keys.onRightPressed: {
        ring.keyUsed();
        stepBy(1);
    }

    Track {
        id: track

        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        value: root.value / root.to
        fillColor: root.muted ? Theme.inkMuted : Theme.accent
        animated: root.animated

        FocusRing {
            id: ring

            control: root
            cornerRadius: track.radius
        }
    }

    // 100 % on a track that goes past it
    Rectangle {
        visible: root.tick && root.to > 1
        x: Math.round(track.width / root.to - width / 2)
        anchors.verticalCenter: track.verticalCenter
        width: Theme.sliderTickWidth
        height: Theme.sliderTickHeight
        color: Theme.inkDim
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
