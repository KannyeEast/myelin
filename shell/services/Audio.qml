pragma Singleton

import QtQuick
import Quickshell

// Mock: sample data, touches nothing on the system. A real backend replaces this
// file and keeps the interface.
Singleton {
    property real volume: 0.65

    function setVolume(value: real): void {
        volume = value;
    }
}
