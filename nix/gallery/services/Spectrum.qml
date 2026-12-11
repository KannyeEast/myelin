pragma Singleton

import QtQuick
import Quickshell

// Gallery fixture for services/Spectrum.qml: still bars from the world
// (spectrum), no cava; [] is silence.
Singleton {
    property bool wanted: false
    readonly property list<real> bars: Fixture.world.spectrum ?? []
}
