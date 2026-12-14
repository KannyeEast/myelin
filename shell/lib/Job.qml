import QtQuick
import Quickshell
import Quickshell.Io

// A one-shot command: run() starts it, finished() brings its exit code and
// what it wrote. A run() while it runs starts it once more after it ended
// (calls meanwhile collapse into that one).
Scope {
    id: root

    property list<string> command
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
        proc.running = true;
    }

    function handleEnd(): void {
        const began = proc.began;
        const again = proc.again;
        proc.again = false;
        if (!again)
            busy = false;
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

        command: root.command
        onStarted: began = true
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
