pragma Singleton

import QtQuick
import Quickshell

// Values as the island writes them. Every layer may use it; it imports only
// Qt and Quickshell (the layer rule of shell/lib/).
Singleton {
    // A fraction (0 to 1) as a whole percent: 0.425 -> "43%"
    function percent(fraction: real): string {
        return Math.round(fraction * 100) + "%";
    }
}
