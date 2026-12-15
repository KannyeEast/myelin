import QtQuick

// Wheel events as steps: the deltas add up to one notch (120, a mouse
// wheel's step; a touchpad sends many small ones), and a turn the other way
// starts over. step(): -1 for a notch up, 1 down, the way the wheel turns
// also under natural scrolling (inverted); 0 until a notch. `interval`: after
// a step the deltas of that many ms are dropped (0: none). Its imports
// follow the rule of shell/lib/ (README, "Controls and patterns").
Timer {
    // The deltas since the last step
    property real sum: 0

    function step(event: var): int {
        if (interval > 0 && running)
            return 0;
        const d = event.angleDelta.y * (event.inverted ? -1 : 1);
        if (d * sum < 0)
            sum = 0;
        sum += d;
        if (Math.abs(sum) < 120)
            return 0;
        const notch = sum > 0 ? -1 : 1;
        sum = 0;
        if (interval > 0)
            restart();
        return notch;
    }
}
