pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Spectrum of what the default output plays, from cava (`cava` on PATH; the
// package wraps it in) with services/cava.conf. Runs only while something sets
// `wanted` (the synth while it may show: the bar open, bar.synth, full
// motion). PipeWire's peak levels can't do this: mastered music is
// peak-limited, so its peaks stay flat through the beat.
Singleton {
    id: root

    property bool wanted: false
    // 0..1 per band. Left half the left channel, right half the right; low
    // frequencies in the centre, high ones at the edges. Empty while nothing
    // plays or cava doesn't run.
    property list<real> bars: []

    // ascii_max_range in cava.conf
    readonly property int range: 100
    // Restarts left after cava exits on its own; one per time it is wanted
    property int retries: 1
    property string lastError: ""
    // Set while a stop on request is on its way (cava then dies by the SIGTERM)
    property bool stopping: false

    onWantedChanged: {
        retry.stop();
        retries = 1;
        lastError = "";
        if (!wanted && cava.running)
            stopping = true;
        cava.running = wanted;
    }

    function parse(line: string): void {
        // stdout also carries cava's terminal title and notes about its shader files
        if (!/^(\d+;)+$/.test(line))
            return;
        bars = line.slice(0, -1).split(";").map(v => Math.min(1, Number(v) / range));
        silence.restart();
    }

    function clear(): void {
        silence.stop();
        if (bars.length > 0)
            bars = [];
    }

    function stopped(): void {
        clear();
        // A stop on request is not an error; Process restarts cava by itself
        // when it was wanted again meanwhile
        if (stopping) {
            stopping = false;
            return;
        }
        if (!wanted)
            return;
        if (retries > 0) {
            retries--;
            retry.start();
        } else {
            console.warn(`spectrum: cava stopped, the synth stays hidden${lastError ? ": " + lastError : ""}`);
        }
    }

    Process {
        id: cava

        command: ["cava", "-p", Quickshell.shellPath("services/cava.conf")]
        // cava writes default shader and theme files into $XDG_CONFIG_HOME/cava
        // (else ~/.config/cava) even with -p; keep them out of the user's config.
        // The linter types a JS object as QVariantMap, the property is a
        // QVariantHash; QML converts it at runtime.
        // qmllint disable incompatible-type
        environment: ({
                XDG_CONFIG_HOME: Quickshell.cacheDir
            })
        // qmllint enable incompatible-type

        // Also after a failed start (cava missing), which sends no exited()
        onRunningChanged: if (!running)
            root.stopped()

        stdout: SplitParser {
            onRead: line => root.parse(line)
        }
        stderr: SplitParser {
            onRead: line => root.lastError = line
        }
    }

    // E.g. PipeWire restarting under cava
    Timer {
        id: retry
        interval: 2000
        onTriggered: if (root.wanted && !cava.running)
            cava.running = true
    }

    // No frame for a while (cava sleeps after 1 s of silence, or stalls):
    // no bars, so the synth fades out about 2 s after the sound stopped
    Timer {
        id: silence
        interval: 1000
        onTriggered: root.clear()
    }
}
