pragma ComponentBehavior: Bound

import QtQuick

import qs.theme
import qs.widgets

// A number with − and + beside it: `value` (its `unit` after it, dimmer)
// from `min` to `max`, by `step`. A press on − or + steps once; held, it
// repeats (after Theme.stepRepeatDelay, every Theme.stepRepeatInterval)
// until released or the end is reached. Each step emits `moved(value)`: the
// value plus or minus `step`, rounded to the step's decimals (0.1 steps never
// drift to 0.30000000000000004) and kept within min..max. − is disabled at
// `min`, + at `max`. Left and Right step while it has the keyboard focus (a
// view gives it); the focus ring shows then, and hides again once the
// pointer steps it. The buttons grab their press, so a row under the stepper
// doesn't see it.
Item {
    id: root

    property real value: 0
    property real min: -Infinity
    property real max: Infinity
    property real step: 1
    property string unit: ""

    // The step's decimals: the value is rounded to them
    readonly property int decimals: {
        const s = String(step);
        const dot = s.indexOf(".");
        return dot < 0 ? 0 : s.length - dot - 1;
    }
    readonly property bool atMin: value <= min
    readonly property bool atMax: value >= max

    signal moved(value: real)

    // `value` moved by `steps` steps, rounded and kept within min..max
    function stepped(steps: int): real {
        const v = Number((value + steps * step).toFixed(decimals));
        return Math.max(min, Math.min(max, v));
    }

    // Steps `steps` times (one direction); false when already at that end
    function stepBy(steps: int): bool {
        if (steps < 0 && atMin || steps > 0 && atMax)
            return false;
        moved(stepped(steps));
        return true;
    }

    implicitWidth: line.implicitWidth
    implicitHeight: line.implicitHeight

    Accessible.role: Accessible.SpinBox
    Accessible.name: valueLabel.text + root.unit

    Keys.onLeftPressed: {
        ring.keyUsed();
        stepBy(-1);
    }
    Keys.onRightPressed: {
        ring.keyUsed();
        stepBy(1);
    }

    FocusRing {
        id: ring

        control: root
        cornerRadius: Theme.controlRadius
    }

    // − or +: steps by `steps` on a press, again while held
    component StepButton: Rectangle {
        id: button

        required property int steps
        // Held down and still able to step: at its end the button turns
        // disabled, which stops the repeat
        readonly property bool held: tap.pressed && enabled

        width: Theme.iconButtonSize
        height: Theme.iconButtonSize
        radius: Theme.controlRadius
        color: Theme.fillStrong
        enabled: steps < 0 ? !root.atMin : !root.atMax
        opacity: enabled ? 1 : Theme.disabledOpacity

        Accessible.role: Accessible.Button
        Accessible.name: steps < 0 ? "Less" : "More"

        onHeldChanged: {
            if (!held) {
                repeat.stop();
                return;
            }
            ring.pointerUsed();
            root.stepBy(steps);
            repeat.interval = Theme.stepRepeatDelay;
            repeat.start();
        }

        HoverFill {
            radius: button.radius
            color: tap.pressed ? Theme.pressShade : Theme.lift
            shown: hover.hovered || tap.pressed
        }

        HoverHandler {
            id: hover
        }

        TapHandler {
            id: tap

            gesturePolicy: TapHandler.WithinBounds
        }

        Timer {
            id: repeat

            repeat: true
            onTriggered: {
                interval = Theme.stepRepeatInterval;
                root.stepBy(button.steps);
            }
        }

        Icon {
            anchors.centerIn: parent
            width: Theme.buttonIconSize
            height: Theme.buttonIconSize
            path: button.steps < 0 ? Icons.minus : Icons.plus
            color: hover.hovered && button.enabled ? Theme.ink : Theme.inkDim
        }
    }

    Row {
        id: line

        spacing: Theme.gap

        StepButton {
            id: less

            steps: -1
        }

        // The value and its unit, centred in Theme.stepperValueWidth at least
        Item {
            width: Math.max(Theme.stepperValueWidth, Math.ceil(valueRow.implicitWidth))
            height: Theme.iconButtonSize

            Row {
                id: valueRow

                anchors.centerIn: parent

                Label {
                    id: valueLabel

                    text: String(Number(root.value.toFixed(6)))
                    tabular: true
                }

                Label {
                    visible: root.unit !== ""
                    text: root.unit
                    color: Theme.inkMuted
                }
            }
        }

        StepButton {
            id: more

            steps: 1
        }
    }
}
