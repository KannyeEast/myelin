pragma Singleton

import QtQuick
import Quickshell
import qs.lib

// Spectrum of what the default output plays, from cava (`cava` on the shell's
// PATH; README, Dependencies) with services/cava.conf. Runs only while something sets
// `wanted` (the synth while it may show: the bar open, bar.synth, full
// motion, the media module on). PipeWire's peak levels can't do this: mastered music is
// peak-limited, so its peaks stay flat through the beat.
Singleton {
    id: root

    property bool wanted: false
    // 0..1 per band. Left half the left channel, right half the right; low
    // frequencies in the centre, high ones at the edges. Square-rooted, so a
    // quiet guitar or voice still lights a dot while loud bass stays below the
    // top (cava's scale is fixed: cava.conf). Empty while nothing plays or
    // cava doesn't run.
    property list<real> bars: []

    // ascii_max_range in cava.conf
    readonly property int range: 100

    function parse(line: string): void {
        // stdout also carries cava's terminal title and notes about its shader files
        if (!/^(\d+;)+$/.test(line))
            return;
        bars = line.slice(0, -1).split(";").map(v => Math.sqrt(Math.min(1, Number(v) / range)));
        silence.restart();
    }

    function clear(): void {
        silence.stop();
        if (bars.length > 0)
            bars = [];
    }

    // Started again once, 2 s after it ended on its own or could not be
    // started (e.g. PipeWire restarting under it), each time it is wanted
    Supervised {
        id: cava

        command: ["cava", "-p", Quickshell.shellPath("services/cava.conf")]
        // cava writes default shader and theme files into $XDG_CONFIG_HOME/cava
        // (else ~/.config/cava) even with -p; keep them out of the user's config.
        environment: ({
                XDG_CONFIG_HOME: Quickshell.cacheDir
            })
        wanted: root.wanted
        backoff: [2000]
        retries: 1
        retryFailedStart: true

        onLine: text => root.parse(text)
        onEnded: root.clear()
        onGaveUp: console.warn(`spectrum: cava stopped, the synth stays hidden${cava.lastError ? ": " + cava.lastError : ""}`)
    }

    // No frame for a while (cava sleeps after 1 s of silence, or stalls):
    // no bars (the synth has already faded at the first silent frame)
    Timer {
        id: silence
        interval: 1000
        onTriggered: root.clear()
    }
}
