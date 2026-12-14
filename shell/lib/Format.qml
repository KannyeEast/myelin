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

    // A link speed in Mb/s: 866 -> "866 Mb/s", 1000 -> "1 Gb/s", 2500 ->
    // "2.5 Gb/s"
    function bitrate(mbps: real): string {
        return mbps >= 1000 ? `${Math.round(mbps / 100) / 10} Gb/s` : `${Math.round(mbps)} Mb/s`;
    }
}
