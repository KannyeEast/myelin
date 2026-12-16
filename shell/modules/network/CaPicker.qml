import QtQuick
import Quickshell
import Quickshell.Io

// The CA certificate's file chooser: zenity's file selection. GTK hands it
// to the desktop portal's chooser where there is one (zenity 4 on GTK 4
// reads GDK_DEBUG=portals, zenity 3 on GTK 3 GTK_USE_PORTAL=1), else it
// shows its own. pick(start) opens it in the folder of `start` when that is
// an absolute path, else in the home folder; the file chosen comes back as
// picked(path). Cancel (exit 1) and an empty answer bring nothing; another
// exit code warns. stop() ends it (zenity terminated, its dialog with it);
// that exit is no failure. The Process kills zenity when the view goes (a
// reload, the module turned off).
Scope {
    id: root

    // The chooser is open
    readonly property bool running: chooser.running

    signal picked(string path)

    function pick(start: string): void {
        if (chooser.running)
            return;
        const folder = start.startsWith("/") ? start.substring(0, start.lastIndexOf("/") + 1) : Quickshell.env("HOME") + "/";
        chooser.command = ["zenity", "--file-selection", "--title=CA certificate", "--file-filter=Certificates | *.pem *.crt *.cer *.der", "--file-filter=All files | *", "--filename=" + folder];
        chooser.stopped = false;
        chooser.running = true;
    }

    function stop(): void {
        if (!chooser.running)
            return;
        chooser.stopped = true;
        chooser.running = false;
    }

    Process {
        id: chooser

        // stop() ended this run
        property bool stopped: false

        // The linter types a JS object as QVariantMap, the property is a
        // QVariantHash; QML converts it at runtime. Merged into the shell's
        // environment.
        // qmllint disable incompatible-type
        environment: ({
                GDK_DEBUG: "portals",
                GTK_USE_PORTAL: "1"
            })
        // qmllint enable incompatible-type

        onExited: code => {
            if (stopped)
                return;
            const path = answer.text.endsWith("\n") ? answer.text.slice(0, -1) : answer.text;
            if (code === 0 && path !== "")
                root.picked(path);
            else if (code !== 0 && code !== 1)
                console.warn(`network: the CA file chooser (zenity) failed (${code}): ${errors.text.trim().split("\n").pop()}`);
        }

        stdout: StdioCollector {
            id: answer
        }
        stderr: StdioCollector {
            id: errors
        }
    }
}
