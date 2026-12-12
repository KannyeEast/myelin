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
    readonly property string longDate: Qt.formatDateTime(now, "dddd d MMMM")
    readonly property int week: isoWeek(now)

    function isoWeek(d: var): int {
        const t = new Date(Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()));
        t.setUTCDate(t.getUTCDate() + 4 - (t.getUTCDay() || 7));
        const start = Date.UTC(t.getUTCFullYear(), 0, 1);
        return Math.ceil(((t.getTime() - start) / 86400000 + 1) / 7);
    }

    function showsSeconds(format: string): bool {
        return format.replace(/'[^']*'/g, "").includes("s");
    }
}
