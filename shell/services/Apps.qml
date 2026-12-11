pragma Singleton

import QtQuick
import Quickshell

// The launcher's apps: the system's desktop entries (Quickshell's
// DesktopEntries: Type=Application, not Hidden or NoDisplay, rescanned when
// the files change), searched and ranked by how well they match and how often
// they were launched (AppUsage), and started through Launch.
//
// An item (in `entries` and search results) is { entry (the DesktopEntry),
// id, name, generic, icon, actions, keys }, where keys holds the search texts
// lowercased with accents dropped. Items are made once per scan, so a list
// showing them keeps its rows while the query changes.
Singleton {
    id: root

    // qmllint disable missing-property
    readonly property var applications: DesktopEntries.applications.values
    // qmllint enable missing-property

    property var entries: []

    // Lowercase without accents ("É" -> "e")
    function fold(s: var): string {
        return String(s ?? "").normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase();
    }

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
                keys: {
                    name: fold(e.name || e.id),
                    generic: fold(e.genericName),
                    keywords: Array.from(e.keywords).map(k => fold(k)),
                    id: fold(e.id),
                    comment: fold(e.comment),
                    categories: Array.from(e.categories).map(c => fold(c))
                }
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

    // Items matching `query`, best first, at most launcher.maxResults. An
    // empty query lists all, the most launched first, then by name.
    //
    // A match in the name ranks above one in the generic name ("Web Browser"),
    // keywords, desktop id, comment and categories; within the name: the
    // whole name, its start, a word's start, anywhere, the letters in order
    // ("ffx"), a typo. Launches add a bonus that is capped below the gap
    // between a match at the name's start and one in its middle, so an app
    // used often never beats a much better match.
    function search(query: string): var {
        // Read here so a binding on search() follows new counts
        const counts = usage.apps;
        const q = fold(query.trim());
        const scored = [];
        for (const item of entries) {
            const count = counts[item.id]?.count ?? 0;
            if (q === "") {
                scored.push({
                    item: item,
                    score: 0,
                    count: count
                });
                continue;
            }
            const s = score(item.keys, q);
            if (s > 0)
                scored.push({
                    item: item,
                    score: s + usageBonus(count),
                    count: count
                });
        }
        scored.sort((a, b) => b.score - a.score || b.count - a.count || a.item.name.localeCompare(b.item.name));
        return scored.slice(0, Settings.launcher.maxResults).map(s => s.item);
    }

    function usageBonus(count: int): int {
        return Math.min(150, Math.round(40 * Math.log2(1 + count)));
    }

    function score(k: var, q: string): real {
        let best = 0;
        const name = matchTier(k.name, q);
        if (name > 0) {
            // Within a tier, a shorter name (more of it typed) first
            best = [0, 600, 800, 900, 1000][name] + 20 * q.length / Math.max(1, k.name.length);
        } else if (q.length >= 2 && subsequence(k.name, q) > 0) {
            best = 300 + 100 * subsequence(k.name, q);
        }
        if (best === 0) {
            const d = typo(k.name, q);
            if (d > 0)
                best = 350 - 25 * d;
        }
        best = Math.max(best, [0, 400, 500, 500, 550][matchTier(k.generic, q)]);
        for (const kw of k.keywords)
            best = Math.max(best, [0, 300, 450, 450, 500][matchTier(kw, q)]);
        best = Math.max(best, [0, 350, 400, 400, 400][matchTier(k.id, q)]);
        if (q.length >= 3) {
            best = Math.max(best, [0, 150, 250, 250, 250][matchTier(k.comment, q)]);
            for (const c of k.categories)
                best = Math.max(best, [0, 0, 0, 200, 200][matchTier(c, q)]);
        }
        return best;
    }

    // 4: equal, 3: starts with q, 2: a word starts with q, 1: q inside, 0: none
    function matchTier(text: string, q: string): int {
        if (text === "")
            return 0;
        if (text === q)
            return 4;
        if (text.startsWith(q))
            return 3;
        let i = text.indexOf(q, 1);
        if (i < 0)
            return 0;
        for (; i >= 0; i = text.indexOf(q, i + 1)) {
            if (/[\s\-_.\/]/.test(text[i - 1]))
                return 2;
        }
        return 1;
    }

    // The letters of q (spaces left out) in order in text: how close together
    // they sit (1: next to each other), 0 when they are not all there
    function subsequence(text: string, q: string): real {
        const letters = q.replace(/\s+/g, "");
        let from = 0;
        let first = -1;
        let last = -1;
        for (const ch of letters) {
            const i = text.indexOf(ch, from);
            if (i < 0)
                return 0;
            if (first < 0)
                first = i;
            last = i;
            from = i + 1;
        }
        return letters.length === 0 ? 0 : letters.length / (last - first + 1);
    }

    // The fewest edits (a letter added, dropped, changed or two swapped)
    // between q and the start of a word of text, when it is a small typo
    // (1 edit, 2 from 8 letters on; q of at least 4 letters); else 0
    function typo(text: string, q: string): int {
        if (q.length < 4)
            return 0;
        const limit = q.length >= 8 ? 2 : 1;
        let best = limit + 1;
        const words = text.split(/[\s\-_.\/]+/).concat([text]);
        for (const w of words) {
            for (let len = q.length - 1; len <= q.length + 1; len++) {
                if (len < 1 || len > w.length)
                    continue;
                best = Math.min(best, distance(q, w.substring(0, len)));
            }
        }
        return best <= limit ? best : 0;
    }

    // Optimal string alignment distance (Damerau-Levenshtein without
    // repeated edits of one place)
    function distance(a: string, b: string): int {
        const d = [];
        for (let i = 0; i <= a.length; i++) {
            d.push([i]);
            for (let j = 1; j <= b.length; j++)
                d[i].push(i === 0 ? j : 0);
        }
        for (let i = 1; i <= a.length; i++) {
            for (let j = 1; j <= b.length; j++) {
                const cost = a[i - 1] === b[j - 1] ? 0 : 1;
                let v = Math.min(d[i - 1][j] + 1, d[i][j - 1] + 1, d[i - 1][j - 1] + cost);
                if (i > 1 && j > 1 && a[i - 1] === b[j - 2] && a[i - 2] === b[j - 1])
                    v = Math.min(v, d[i - 2][j - 2] + 1);
                d[i][j] = v;
            }
        }
        return d[a.length][b.length];
    }

    // Starts the app (a terminal app inside launcher.terminal) and counts it
    function launch(item: var): void {
        const e = item.entry;
        if (!e)
            return;
        usage.bump(item.id, item.name);
        Launch.run(e.command, {
            id: item.id,
            name: item.name,
            workingDirectory: e.workingDirectory,
            terminal: e.runInTerminal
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
            terminal: e.runInTerminal
        });
    }

    // Runs a typed command line with sh, in $HOME; not counted
    function runCommand(text: string): void {
        const cmd = text.trim();
        if (cmd === "")
            return;
        Launch.run(["sh", "-c", cmd], {
            id: "run",
            name: cmd
        });
    }
}
