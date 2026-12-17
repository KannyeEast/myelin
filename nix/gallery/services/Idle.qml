pragma Singleton

import QtQuick
import Quickshell

// Gallery fixture for services/Idle.qml: no idle monitors; the idle dim is
// a scenario of its own (the gallery draws it over the context shot).
// keepAwake starts as the world's (idle.keepAwake) and takes writes (the
// power panel's Awake, IPC idle keepAwake).
Singleton {
    property bool keepAwake: Fixture.world.idle?.keepAwake ?? false
    readonly property bool dimmed: false
    // No countdown runs here; the countdown scenarios show its peek
    readonly property real lockAt: 0
}
