pragma Singleton

import QtQuick
import Quickshell

// Values as the island writes them. Every layer may use it; its imports follow
// the rule of shell/lib/ (README, "Controls and patterns").
Singleton {
    // A fraction (0 to 1) as a whole percent: 0.425 -> "43%"
    function percent(fraction: real): string {
        return Math.round(fraction * 100) + "%";
    }
}
