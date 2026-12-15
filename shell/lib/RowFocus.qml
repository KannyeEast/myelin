pragma Singleton

import QtQuick
import Quickshell

// The keyboard focus moving between a panel's rows on Up and Down: the
// rows' controls (sliders, steps, a chip), top to bottom, as "stops". Its
// imports follow the rule of shell/lib/ (README, "Controls and patterns").
Singleton {
    // The index of the stop with the keyboard focus, -1 for none; a stop
    // may be null (a list's row not made yet)
    function focused(stops: var): int {
        return stops.findIndex(c => c !== null && c.activeFocus);
    }

    // The index `delta` stops on from `from` among `count` stops: from none
    // (-1) the first; it stays within them
    function next(from: int, delta: int, count: int): int {
        return from < 0 ? 0 : Math.max(0, Math.min(count - 1, from + delta));
    }
}
