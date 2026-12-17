import QtQuick
import Quickshell
import Quickshell.Io

// A one-shot command: run() starts it, finished() brings its exit code and
// what it wrote. A run() while it runs starts it once more after it ended
// (calls meanwhile collapse into that one).
//
// `input` is written to the command's stdin once, by the next start: that
// start takes it out of the property (so a run queued meanwhile never sends
// it again), writes it once the command runs and closes stdin. A start that
// fails drops it, and so does the end of the last run. Without input the
// command reads an empty stdin. Secrets go this way, never on argv.
Scope {
    id: root

    property list<string> command
    // Variables added to the command's environment
    property var environment: ({})
    // Text for the next start's stdin (taken out at that start)
    property string input: ""
    // From run() until the last run ended
    property bool busy: false

    // `code` -1: the command could not be started (not on PATH, not
    // executable); `out` and `err` are then empty
    signal finished(code: int, out: string, err: string)

    function run(): void {
        if (proc.running)
            proc.again = true;
        else
            start();
    }

    function start(): void {
        busy = true;
        proc.began = false;
        proc.pending = input;
        input = "";
        // Open at the start, closed once it runs: a channel closed before
        // the start stays open in the child (Quickshell 0.3.2), which then
        // never sees the end of its input
        proc.stdinEnabled = true;
        proc.running = true;
    }

    function handleEnd(): void {
        const began = proc.began;
        const again = proc.again;
        proc.again = false;
        // A failed start never wrote it
        proc.pending = "";
        if (!again) {
            busy = false;
            input = "";
        }
        finished(began ? proc.code : -1, began ? out.text : "", began ? err.text : "");
        // Unless a handler of finished() has run it already
        if (again && !proc.running)
            start();
    }

    Process {
        id: proc

        // This run started (false: the command could not be started)
        property bool began: false
        property int code: 0
        // run() was called while running
        property bool again: false
        // This start's stdin, until written
        property string pending: ""

        command: root.command
        environment: root.environment
        onStarted: {
            began = true;
            if (pending !== "")
                write(pending);
            pending = "";
            // Closes stdin once the buffer is written
            stdinEnabled = false;
        }
        onExited: c => code = c
        // Also after a failed start, which sends no exited()
        onRunningChanged: if (!running)
            root.handleEnd()

        stdout: StdioCollector {
            id: out
        }
        stderr: StdioCollector {
            id: err
        }
    }
}
