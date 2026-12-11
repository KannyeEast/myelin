pragma Singleton

import QtQuick
import Quickshell

// Gallery fixture for services/Clock.qml: the same texts from the world's
// fixed time (Fixture.now) instead of the system clock.
Singleton {
    id: root

    readonly property bool seconds: showsSeconds(Settings.clock.time) || showsSeconds(Settings.clock.date)
    readonly property date now: Fixture.now
    readonly property string time: Qt.formatDateTime(now, Settings.clock.time)
    readonly property string date: Qt.formatDateTime(now, Settings.clock.date)
    readonly property string bar: Settings.clock.bar.split("{time}").join(time).split("{date}").join(date)

    function showsSeconds(format: string): bool {
        return format.replace(/'[^']*'/g, "").includes("s");
    }
}
