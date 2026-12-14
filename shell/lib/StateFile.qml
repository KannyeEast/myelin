import QtQuick
import Quickshell
import Quickshell.Io

// A file the shell keeps its own state in (JSON or any text), read once and
// written whole. The user gives the format: parse(text) turns the file's
// text into its data (null when the text isn't such a file), serialize()
// gives the text to write, loaded(data) takes the data once read. Nothing is
// written before the file was read, and a file parse() refuses is never
// written (`broken`): the user keeps its state in memory and says so in
// loaded(). A missing or unreadable file reads as "" (parse decides what
// that is). The folder and file are the user's to make (Paths.prepare)
// before it sets `path`. Every layer may use it; its imports follow the
// rule of shell/lib/ (README, "Controls and patterns").
Scope {
    id: root

    // The file; reading starts once it is set
    property string path: ""
    // text -> data, or null when the text can't be read as such
    property var parse: text => null
    // -> the text to write
    property var serialize: () => ""
    // data -> nothing: takes the file's data as parse() gave it (null:
    // broken) and merges what came before it; `ready` turns true after it.
    // A callback, not a signal: a signal's var argument reaches its handler
    // as a QVariant copy (an object's keys sorted, an array no Array), which
    // would reorder the keys the file is written with.
    property var loaded: value => {}

    // The file was read (and loaded() ran); save() writes from now on
    property bool ready: false
    // parse() refused the file: it is never written
    property bool broken: false

    // Writes serialize() on the next turn of the event loop: calls in the
    // same turn write once. Nothing is written while the file isn't read
    // yet or is broken (checked when the write is due).
    function save(): void {
        saveTimer.restart();
    }

    function read(text: string): void {
        const value = root.parse(text);
        root.broken = value === null;
        root.loaded(value);
        root.ready = true;
    }

    FileView {
        id: file

        path: root.path
        // Only this shell writes it
        watchChanges: false
        printErrors: false
        onLoaded: root.read(text())
        onLoadFailed: root.read("")
    }

    Timer {
        id: saveTimer

        interval: 0
        onTriggered: {
            if (root.ready && !root.broken)
                file.setText(root.serialize());
        }
    }
}
