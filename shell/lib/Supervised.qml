import QtQuick
import Quickshell
import Quickshell.Io

// A long-running command kept running while `wanted` is true. It starts
// when `wanted` turns true (or at creation when it already is) and is
// stopped (SIGTERM) when `wanted` turns false; a stop on request is not a
// failure. A run that ends on its own is a crash: it is started again after
// a delay from `backoff` while `retries` allow, else `gaveUp()`. A command
// that could not be started at all (not on PATH) is retried the same way
// only with `retryFailedStart`. Each time `wanted` turns true the count of
// failures starts afresh. Callers write their own warnings from the
// signals.
Scope {
    id: root

    property list<string> command
    // Variables added to the command's environment
    property var environment: ({})
    property bool wanted: false
    // The delay (ms) before the first restart, the second, ...; the last one
    // repeats
    property list<int> backoff: [1000]
    // Restarts after failures in a row; -1: no limit
    property int retries: -1
    // A run longer than this (ms) was a good one: the failure after it counts
    // as the first again. 0: never.
    property int resetAfter: 0
    // Retry a command that could not be started, like a crash
    property bool retryFailedStart: false
    // The last non-empty line the current run wrote to stderr; cleared on
    // each start
    property string lastError: ""

    // One line of stdout, without the newline
    signal line(text: string)
    // One line of stderr, without the newline
    signal errorLine(text: string)
    // A run ended: on its own, on request, or it could not be started
    signal ended
    // A restart after a failure is about to start
    signal retrying
    // The command could not be started (not on PATH, not executable)
    signal failedStart
    // A run ended on its own; `failures`: how many in a row, this one
    // included
    signal crashed(failures: int)
    // No restart left: it stays stopped until `wanted` turns true again or
    // restart()
    signal gaveUp

    // Starts afresh: forgets the failures so far and a pending restart; a
    // run still going is stopped first and started again once it ended.
    // Does nothing while not wanted.
    function restart(): void {
        proc.failures = 0;
        retry.stop();
        if (!wanted)
            return;
        if (proc.running)
            halt();
        else
            start();
    }

    // Only while not running: Process set running while it runs starts the
    // command again by itself once this run ended
    function start(): void {
        lastError = "";
        proc.began = false;
        proc.running = true;
    }

    // Also cancels a start still waiting for Quickshell's reload to finish
    function halt(): void {
        if (proc.running)
            proc.stopping = true;
        proc.running = false;
    }

    // After each signal: a handler that called restart() has started a new
    // run, which owns what follows; this end decides nothing more.
    function handleEnd(): void {
        const requested = proc.stopping;
        const began = proc.began;
        proc.stopping = false;
        ended();
        if (proc.running)
            return;
        if (requested) {
            // Wanted again while the stop was on its way
            if (wanted)
                start();
            return;
        }
        if (!wanted)
            return;
        if (!began) {
            failedStart();
            if (proc.running || !retryFailedStart)
                return;
        } else if (resetAfter > 0 && Date.now() - proc.startedAt > resetAfter) {
            proc.failures = 0;
        }
        proc.failures++;
        if (began) {
            crashed(proc.failures);
            if (proc.running)
                return;
        }
        if (retries >= 0 && proc.failures > retries) {
            gaveUp();
            return;
        }
        retry.interval = backoff[Math.min(proc.failures, backoff.length) - 1];
        retry.start();
    }

    // Also at creation when `wanted` starts out true (a change from false)
    onWantedChanged: {
        if (wanted) {
            restart();
        } else {
            retry.stop();
            halt();
        }
    }

    Process {
        id: proc

        // This run started (false: the command could not be started)
        property bool began: false
        property real startedAt: 0
        // A stop on request is on its way
        property bool stopping: false
        // Ends on their own in a row (failed starts too with retryFailedStart)
        property int failures: 0

        command: root.command
        environment: root.environment

        onStarted: {
            began = true;
            startedAt = Date.now();
        }
        // Also after a failed start, which sends no exited()
        onRunningChanged: if (!running)
            root.handleEnd()

        // SplitParser can hand an empty line over glued to the front of the
        // next one ("\n..."): split again
        stdout: SplitParser {
            onRead: text => {
                for (const l of text.split("\n"))
                    root.line(l);
            }
        }
        stderr: SplitParser {
            onRead: text => {
                for (const l of text.split("\n")) {
                    if (l !== "")
                        root.lastError = l;
                    root.errorLine(l);
                }
            }
        }
    }

    Timer {
        id: retry

        onTriggered: if (root.wanted && !proc.running) {
            root.retrying();
            root.start();
        }
    }
}
