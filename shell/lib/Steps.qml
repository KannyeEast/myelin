pragma Singleton

import QtQuick
import Quickshell

// A level (0 to `to`, above 1 for a boost) moved by a slider or a key: whole
// percents, never past `to`. Its imports follow the rule of shell/lib/
// (README, "Controls and patterns").
Singleton {
    // `v` in whole percents (0.01), within 0..to
    function snapped(v: real, to: real): real {
        return Math.max(0, Math.min(to, Math.round(v * 100) / 100));
    }

    // `steps` times `step` up (or down) from `value`, landing on a multiple
    // of `step`; -1 for no move: no steps, or up from a value already at
    // `to` or past it (boosted by another mixer: it stays)
    function by(value: real, steps: int, step: real, to: real): real {
        if (steps === 0 || steps > 0 && value >= to)
            return -1;
        return snapped(Math.round((Math.min(to, value) + steps * step) / step) * step, to);
    }
}
