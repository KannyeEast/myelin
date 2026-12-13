pragma Singleton

import QtQuick
import Quickshell

// Gallery fixture for services/GnomeTheme.qml: GNOME's color-scheme and
// accent-color from the world's `gnome` (the dconf values without quotes;
// left out = unset) instead of dconf. The default world is dark and blue.
Singleton {
    readonly property string colorScheme: Fixture.world.gnome?.colorScheme ?? ""
    readonly property string accentColor: Fixture.world.gnome?.accentColor ?? ""
}
