pragma Singleton

import QtQuick
import Quickshell

// Mock: sample data, touches nothing on the system. A real backend replaces this
// file and keeps the interface.
Singleton {
    property real level: 0.8

    function setLevel(value: real): void {
        level = value;
    }
}
