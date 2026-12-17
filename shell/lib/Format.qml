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

    // A time in seconds to the minute: "3 h 10 min", "40 min", "2 h"; under
    // a minute "1 min"
    function duration(seconds: real): string {
        const total = Math.max(1, Math.round(seconds / 60));
        const h = Math.floor(total / 60);
        const m = total % 60;
        return h === 0 ? `${m} min` : m === 0 ? `${h} h` : `${h} h ${m} min`;
    }

    // An uptime in seconds, in its largest unit: "14d", "5h", "12m"
    function uptimeText(seconds: real): string {
        const m = Math.floor(seconds / 60);
        return m >= 1440 ? `${Math.floor(m / 1440)}d` : m >= 60 ? `${Math.floor(m / 60)}h` : `${m}m`;
    }

    // What follows a value for its unit: "%" glued ("5%"), any other after
    // a space ("300 ms"), nothing without one
    function unitText(unit: string): string {
        return unit === "" || unit === "%" ? unit : " " + unit;
    }

    // A value with its unit: "5%", "300 ms"
    function withUnit(value: var, unit: string): string {
        return String(value) + unitText(unit);
    }

    // Who records from the microphone: "in use by Discord, OBS"; "" for
    // no names
    function inUseBy(apps: list<string>): string {
        return apps.length > 0 ? "in use by " + apps.join(", ") : "";
    }

    // A link speed in Mb/s: 866 -> "866 Mb/s", 1000 -> "1 Gb/s", 2500 ->
    // "2.5 Gb/s"
    function bitrate(mbps: real): string {
        return mbps >= 1000 ? `${Math.round(mbps / 100) / 10} Gb/s` : `${Math.round(mbps)} Mb/s`;
    }
}
