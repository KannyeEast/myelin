pragma Singleton

import QtQuick
import Quickshell

import qs.services

import "../../services/Match.js" as Match

// The launcher's apps: the system's desktop entries (Quickshell's
// DesktopEntries: Type=Application, not Hidden or NoDisplay, rescanned when
// the files change), searched and ordered by how well they match (Match.js)
// and how recently and often they were launched (AppUsage), and started
// through Launch.
//
// An item (in `entries` and search results) is { entry (the DesktopEntry),
// id, name, generic, icon, actions, keys }, where keys holds the search texts
// folded (Match.keys). Items are made once per scan, so a list showing them
// keeps its rows while the query changes; the letters a query lights come
// from ranges(), not from the items.
Singleton {
    id: root

    // qmllint disable missing-property
    readonly property var applications: DesktopEntries.applications.values
    // qmllint enable missing-property

    property var entries: []

    // The commands run from the command mode, newest first (AppUsage)
    readonly property var commands: usage.commands

    function rebuild(): void {
        const items = [];
        for (const e of applications) {
            if (!e)
                continue;
            items.push({
                entry: e,
                id: e.id,
                name: e.name || e.id,
                generic: e.genericName,
                icon: e.icon,
                actions: Array.from(e.actions),
                keys: Match.keys(e.name || e.id, e.genericName, Array.from(e.keywords), e.id, e.comment, Array.from(e.categories), e.command)
            });
        }
        entries = items;
    }

    onApplicationsChanged: Qt.callLater(rebuild)
    Component.onCompleted: rebuild()

    // A rescan may change entries in place without changing the list
    Connections {
        target: DesktopEntries

        function onApplicationsChanged(): void {
            Qt.callLater(root.rebuild);
        }
    }

    AppUsage {
        id: usage

        knownIds: root.entries.map(i => i.id)
    }

    // Items matching `query`, best first, at most 50. An empty query lists
    // all by frecency, then by name.
    //
    // Best first: by tier (Match.js: the whole name, its start, a word's
    // start, its letters in order, then generic name, keywords, desktop id / comment /
    // categories, the program it runs, a typo), within a tier by frecency,
    // then by how much of the name is typed (a shorter name first), then by
    // name.
    function search(query: string): var {
        // Read here so a binding on search() follows new launches
        const launched = usage.apps;
        const now = Date.now();
        const q = Match.fold(query.trim());
        const scored = [];
        for (const item of entries) {
            const tier = q === "" ? 0 : Match.tier(item.keys, q);
            if (q !== "" && tier === 0)
                continue;
            scored.push({
                item: item,
                tier: tier,
                frecency: usage.value(launched[item.id], now),
                typed: q.length / Math.max(1, item.keys.name.length)
            });
        }
        scored.sort((a, b) => a.tier - b.tier || b.frecency - a.frecency || b.typed - a.typed || a.item.name.localeCompare(b.item.name));
        return scored.slice(0, 50).map(s => s.item);
    }

    // The letters `query` lights in an item: { name, generic }, lists of
    // [start, end) ranges in item.name and item.generic (Match.ranges)
    function ranges(keys: var, query: string): var {
        return Match.ranges(keys, Match.fold(query.trim()));
    }

    // The app's actions whose name holds `query` (case and accents ignored),
    // in the entry's order
    function actionsMatching(item: var, query: string): var {
        const q = Match.fold(query.trim());
        return item.actions.filter(a => q === "" || Match.fold(a.name).includes(q));
    }

    // Starts the app (a terminal app inside launcher.terminal) and counts it;
    // one that fails to start shows a notification (Launch's watch)
    function launch(item: var): void {
        const e = item.entry;
        if (!e)
            return;
        usage.bump(item.id, item.name);
        Launch.run(e.command, {
            id: item.id,
            name: item.name,
            workingDirectory: e.workingDirectory,
            terminal: e.runInTerminal ? root.terminal() : null,
            watch: "app",
            icon: item.icon
        });
    }

    // Runs one of the app's actions ("New private window"); it counts for the
    // app. Actions have no Terminal key of their own: the app's applies.
    function launchAction(item: var, action: var): void {
        const e = item.entry;
        if (!e || !action)
            return;
        usage.bump(item.id, item.name);
        Launch.run(action.command, {
            id: item.id,
            name: `${item.name}: ${action.name}`,
            workingDirectory: e.workingDirectory,
            terminal: e.runInTerminal ? root.terminal() : null,
            watch: "app",
            icon: item.icon
        });
    }

    // launcher.terminal as its words, the command line an app or a command
    // runs inside (Launch's `terminal`); warns when it is the default and
    // that isn't installed
    function terminal(): var {
        const argv = splitCommand(Settings.launcher.terminal);
        if (Tools.checked && argv[0] === "xdg-terminal-exec" && !Tools.available("xdg-terminal-exec"))
            console.warn("launch: xdg-terminal-exec not found; install it or set launcher.terminal");
        return argv;
    }

    // A command line as its words, launcher.terminal's grammar (its pattern
    // accepts what this splits): spaces and tabs separate words; '...' keeps
    // every character; "..." groups, a backslash in it escapes only " \ `
    // and $ (before anything else it stays); outside quotes a backslash
    // keeps the next character; "" and '' are an empty word. No variables,
    // no ~, no globbing, no shell. null for an unclosed quote or a trailing
    // backslash.
    function splitCommand(text: string): var {
        const words = [];
        // The word being read; null between words
        let word = null;
        let i = 0;
        while (i < text.length) {
            const c = text[i];
            if (c === " " || c === "\t") {
                if (word !== null)
                    words.push(word);
                word = null;
                i++;
                continue;
            }
            word = word ?? "";
            if (c === "\\") {
                if (i + 1 >= text.length)
                    return null;
                word += text[i + 1];
                i += 2;
            } else if (c === "'") {
                const end = text.indexOf("'", i + 1);
                if (end < 0)
                    return null;
                word += text.slice(i + 1, end);
                i = end + 1;
            } else if (c === '"') {
                i++;
                while (text[i] !== '"') {
                    if (i >= text.length)
                        return null;
                    if (text[i] === "\\" && i + 1 < text.length && '"\\`$'.includes(text[i + 1])) {
                        word += text[i + 1];
                        i += 2;
                    } else {
                        word += text[i];
                        i++;
                    }
                }
                i++;
            } else {
                word += c;
                i++;
            }
        }
        if (word !== null)
            words.push(word);
        return words;
    }

    // Runs a typed command line with sh, in $HOME (`terminal`: inside
    // launcher.terminal; else its output goes to the journal); not counted
    // for an app, kept for Recent. One that fails within its first seconds
    // shows a notification (Launch's watch). Typed with a leading space it
    // leaves no trace of its text: not kept for Recent, not logged, named
    // "Command" (scope description, the notification, which isn't saved).
    function runCommand(text: string, terminal: bool): void {
        const cmd = text.trim();
        if (cmd === "")
            return;
        const keep = !text.startsWith(" ");
        usage.remember(text);
        Launch.run(["sh", "-c", cmd], {
            id: "run",
            name: keep ? cmd : "Command",
            keep: keep,
            terminal: terminal ? root.terminal() : null,
            journal: !terminal,
            watch: "command",
            icon: "utilities-terminal"
        });
    }
}
