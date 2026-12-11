pragma Singleton

import QtQuick
import Quickshell

// Gallery fixture for services/Idle.qml: no idle monitors; the idle dim is
// a scenario of its own (the gallery draws it over the context shot).
Singleton {
    property bool keepAwake: false
    readonly property bool dimmed: false
}
