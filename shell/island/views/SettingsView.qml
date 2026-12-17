pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.controls
import qs.island
import qs.lib
import qs.patterns
import qs.registry
import qs.services
import qs.theme
import qs.widgets
import "../../services/Match.js" as Match

// Settings: every key the page shows (not `advanced`), with the value in
// effect, grouped: the core's groups (CoreSettings.groups) and one per
// module (its first panel's title and icon, in the dock's order; its
// <module>.enable first). The root lists the groups (the count of rows,
// "n changed" in the accent while overrides.json holds some); Enter, Right
// or a click opens one (the field's back chip, Left at the start of the
// text, Backspace on the empty field or Esc on it go back). Typing searches
// the open group, or at the root every group ("Group · Label" rows; Right
// opens the row's group with it selected): every word of the query in the
// label, the key path or the group's title, any case, accents ignored
// (Match.fold); the matched letters light.
//
// A row: its label, its key path (mono) under it and the control for its
// kind: a switch (boolean), a segmented control (one of a few strings, each
// the value with a capital first letter), a Stepper (a number: Key.step, else
// 1 for a whole number, within min..max, with its unit),
// a boxed field (text: Enter or leaving it sets it, Esc puts it back; a
// refused text shows why under the label and changes nothing) or a summary
// with Open file (a list or map, and the palette as one row: edited in the
// settings file; Copy in its place while no writable settings file or no
// xdg-open is there). A change applies at once and goes to overrides.json
// (Settings.setOverride, written when the page closes at the latest); a
// changed row has a dot before its label and Reset (back to the files'
// value). A value a file got wrong shows a warn line in place of the key:
// the value, the file, why, and the value in effect and where it comes from.
//
// Read-only (declared) when settings.overrides is false, overrides.json
// can't be used (not valid JSON, can't be read), or the user's settings.json
// exists and isn't writable (a Nix store link): a lock line says which,
// values show as text, and the copy button on the row under the pointer (or
// Ctrl+C on the selected row) puts the row as JSON on the clipboard, to
// paste into the declared config. What overrides.json holds keeps its dot
// and Reset (also while settings.overrides is false, so it can be cleaned
// up); while overrides.json can't be used, Reset is hidden: nothing writes
// over it.
ListPanel {
    id: root

    // The user's settings file, as the check on opening found it: "rw"
    // (writable), "ro" (read-only: declared) or "none" (not there)
    property string fileState: "none"
    // Checks the file on each opening (the gallery turns it off and sets
    // fileState itself)
    property bool probeFile: true
    // Open file is offered: the user's file is there, writable, and
    // xdg-open is on PATH
    property bool canOpen: fileState === "rw" && Tools.available("xdg-open")
    readonly property bool readOnly: !Settings.overridesOn || Settings.overridesBroken || fileState === "ro"
    readonly property string lockText: !Settings.overridesOn ? "Read-only: settings.overrides is false" : Settings.overridesBroken ? `overrides.json ${Settings.overridesProblem} · read-only` : "Declared in settings.json · read-only"
    // The text the last copy put on the clipboard
    property string lastCopy: ""
    // A refused change: { key, text } (the row shows the text), or null
    property var refused: null

    // The group open, by id; "" at the root
    property string groupId: ""
    readonly property var groups: buildGroups(Settings.entries, Views.all)
    readonly property var current: groups.find(g => g.id === groupId) ?? null
    readonly property string query: search.text
    // The query's words, folded
    readonly property var words: Match.fold(query).split(/\s+/).filter(w => w !== "")
    readonly property var results: {
        if (current === null && words.length === 0)
            return groups;
        const pool = current ? current.rows : groups.reduce((all, g) => all.concat(g.rows), []);
        return pool.filter(r => words.every(w => r.folded.includes(w)));
    }
    // A row to select once its group opens (Right on a search result)
    property string pendingKey: ""
    // The key help shows in place of the rows
    property alias helpOpen: help.open

    readonly property var keyList: {
        const rows = [
            {
                keys: "↑ ↓ · Ctrl+J/K",
                text: "Move the selection"
            },
            {
                keys: "Enter · →",
                text: "Open the group"
            }
        ];
        if (!readOnly)
            rows.push({
                keys: "Enter",
                text: "Switch, next choice, edit the text"
            }, {
                keys: "Ctrl+← · Ctrl+→",
                text: "Step a number or a choice"
            });
        rows.push({
            keys: "Ctrl+R",
            text: "Reset the row to the files' value"
        });
        if (readOnly)
            rows.push({
                keys: "Ctrl+C",
                text: "Copy the row as JSON"
            });
        return rows.concat([
            {
                keys: "← · Backspace",
                text: "Back to the groups"
            },
            {
                keys: "Esc",
                text: groupId === "" ? escText : escClears ? "Clear the field; back when empty" : "Back when the field is empty; else close"
            },
            {
                keys: "F1 · ?",
                text: "These keys"
            }
        ]);
    }

    // What a key's value is: "bool", "enum", "number", "text" or "list"
    // (also a map)
    function kindOf(key: string): string {
        const d = Settings.defaultAt(key);
        if (typeof d === "boolean")
            return "bool";
        if (typeof d === "object")
            return "list";
        if ((Settings.rules[key]?.oneOf ?? []).length > 0)
            return "enum";
        return typeof d === "number" ? "number" : "text";
    }

    // The groups and their rows. A row: { kind, key, keys (what it shows:
    // the palette row all palette.* keys), label, unit, step (a number's:
    // stepOf), group (its title), groupId, folded (what search looks in) };
    // a group: { kind "group", id, title, icon, rows, folded }.
    function buildGroups(entries: var, views: var): var {
        const shown = entries.filter(e => !e.advanced);
        const word = e => e.key.split(".")[0];
        const out = [];
        const make = (id, title, icon, list) => {
            const rows = [];
            for (const e of list) {
                if (word(e) === "palette") {
                    const palette = rows.find(r => r.kind === "palette");
                    if (palette) {
                        palette.keys.push(e.key);
                        continue;
                    }
                }
                const kind = word(e) === "palette" ? "palette" : kindOf(e.key);
                const key = kind === "palette" ? "palette" : e.key;
                const label = kind === "palette" ? "Palette" : e.label;
                rows.push({
                    kind: kind,
                    key: key,
                    keys: [e.key],
                    label: label,
                    unit: kind === "palette" ? "" : e.unit,
                    step: kind === "number" ? stepOf(e) : 0,
                    group: title,
                    groupId: id,
                    folded: Match.fold(`${label} ${key} ${title}`)
                });
            }
            if (rows.length > 0)
                out.push({
                    kind: "group",
                    id: id,
                    title: title,
                    icon: icon,
                    rows: rows,
                    folded: Match.fold(title)
                });
        };
        const coreWords = CoreSettings.groups.reduce((all, g) => all.concat(g.words ?? []), []);
        for (const g of CoreSettings.groups) {
            if (!g.modules) {
                make(`core:${g.title}`, g.title, g.icon, shown.filter(e => e.module === "" && g.words.includes(word(e))));
                continue;
            }
            // One per module, by its first panel's place in the dock
            const names = [...new Set(shown.filter(e => e.module !== "").map(e => e.module))];
            const place = n => {
                const i = views.findIndex(v => v.module === n);
                return i < 0 ? views.length : i;
            };
            names.sort((a, b) => place(a) - place(b));
            for (const n of names) {
                const v = views.find(x => x.module === n);
                make(`module:${n}`, v?.title ?? n.charAt(0).toUpperCase() + n.slice(1), v?.icon ?? "settings", shown.filter(e => e.module === n));
            }
        }
        // A core first word no group names: a group of its own, last
        for (const w of [...new Set(shown.filter(e => e.module === "" && !coreWords.includes(word(e))).map(word))])
            make(`core:${w}`, w.charAt(0).toUpperCase() + w.slice(1), "settings", shown.filter(e => e.module === "" && word(e) === w));
        return out;
    }

    // overrides.json gives the row a value (one of the palette's keys);
    // while settings.overrides is false, what it holds (ignored, but Reset
    // still cleans it up)
    function changed(row: var): bool {
        return row.keys.some(k => Settings.overridesOn ? Settings.isOverridden(k) : !Settings.schema.fileOnly.includes(k) && Settings.holdsIn(Settings.overrides, k));
    }

    // The value as the page shows it in text: a number with its unit
    // ("5%", "300 ms"), on/off, a choice with a capital, a list's summary
    function valueText(row: var): string {
        if (row.kind === "palette")
            return `${row.keys.length} colours`;
        const v = Settings.valueAt(row.key);
        switch (row.kind) {
        case "bool":
            return v ? "on" : "off";
        case "enum":
            return choiceText(v);
        case "number":
            return Format.withUnit(v, row.unit);
        case "list":
            // An empty default stands for what the key's doc says (the
            // dock's sections: the registry's groups)
            if (Array.isArray(v) && v.length === 0)
                return JSON.stringify(Settings.defaultAt(row.key)) === "[]" ? "Default" : "None";
            if (Array.isArray(v))
                return v.every(x => typeof x === "string") ? v.join(", ") : `${v.length} ${v.length === 1 ? "item" : "items"}`;
            return `${Object.keys(v).length} items`;
        }
        return String(v);
    }

    function choiceText(v: string): string {
        return v.charAt(0).toUpperCase() + v.slice(1);
    }

    // A file as the warn line names it
    function fileName(path: string): string {
        return path === Settings.path ? "settings.json" : path === Settings.overridesPath ? "overrides.json" : path;
    }

    // A value in a warn line: a string quoted, the rest as JSON
    function shown(v: var): string {
        const text = JSON.stringify(v) ?? String(v);
        return text.length > 40 ? text.slice(0, 39) + "…" : text;
    }

    // The warn line of a value a file got wrong (Settings.issues), e.g.
    // "300 in settings.json is above 150; using the default 100"
    function issueText(key: string, issue: var): string {
        const file = fileName(issue.path);
        if (issue.names)
            return `${issue.names.join(", ")} in ${file}: unknown, left out`;
        const rule = Settings.rules[key] ?? {};
        const v = issue.value;
        const why = typeof v === "number" && rule.max !== undefined && v > rule.max ? `is above ${rule.max}` : typeof v === "number" && rule.min !== undefined && v < rule.min ? `is below ${rule.min}` : issue.text.replace(/, not [^,]*$/, "");
        const now = shown(Settings.valueAt(key));
        const using = Settings.layerOf(key) === "default" ? `the default ${now}` : `${now} from ${fileName(Settings.sourceOf(key))}`;
        return `${shown(v)} in ${file} ${why}; using ${using}`;
    }

    // Sets a key from the page: "" or why not (shown on its row)
    function change(key: string, value: var): string {
        const why = Settings.setOverride(key, value);
        // The key and the value are on the row already
        refused = why === "" ? null : {
            key: key,
            text: (why.startsWith(key + " ") ? why.slice(key.length + 1) : why).replace(/, not [^,]*$/, "")
        };
        return why;
    }

    // Takes the row's keys out of overrides.json
    function reset(row: var): void {
        if (!row || row.kind === "group")
            return;
        for (const k of row.keys)
            Settings.resetOverride(k);
        if (refused?.key === row.key)
            refused = null;
    }

    // Puts the row on the clipboard as JSON, e.g. {"sound":{"max":150}}
    function copy(row: var): void {
        if (!row || row.kind === "group")
            return;
        const tree = row.kind === "palette" ? {
            palette: Settings.values.palette
        } : Settings.nest(row.key, Settings.valueAt(row.key));
        lastCopy = JSON.stringify(tree);
        Quickshell.clipboardText = lastCopy;
    }

    // The row of `key` selected in its group, opened; its text field takes
    // the keyboard (the gallery and the tests)
    function editKey(key: string): void {
        const row = groups.reduce((all, g) => all.concat(g.rows), []).find(r => r.key === key);
        if (!row)
            return;
        pendingKey = key;
        openGroup(row.groupId);
        list.itemAtIndex(selected - topCount)?.edit();
    }

    // The selected row's text field sets its text, as Enter on it does
    function acceptEdit(): void {
        list.itemAtIndex(selected - topCount)?.accept();
    }

    // The keyboard back to the search field (a row's text field is done)
    function focusSearch(): void {
        search.forceActiveFocus();
    }

    function openFile(): void {
        Launch.run(["xdg-open", Settings.path], {
            id: "xdg-open",
            name: "xdg-open"
        });
    }

    function openGroup(id: string): void {
        groupId = id;
        search.setText("");
        const i = pendingKey !== "" ? results.findIndex(r => r.key === pendingKey) : 0;
        pendingKey = "";
        list.positionViewAtBeginning();
        selectAt(Math.max(0, i), false);
    }

    // Back to the groups, the one just left selected
    function back(): void {
        if (groupId === "")
            return;
        const was = groupId;
        groupId = "";
        search.setText("");
        selectAt(Math.max(0, groups.findIndex(g => g.id === was)), false);
    }

    // Enter: a group opens; a row acts by its kind (a switch flips, a
    // choice moves to the next one, wrapping, a text takes the keyboard, a
    // list opens its file)
    function activate(row: var): void {
        if (!row)
            return;
        if (row.kind === "group") {
            openGroup(row.id);
            return;
        }
        if (readOnly || Settings.schema.fileOnly.includes(row.key))
            return;
        const v = Settings.valueAt(row.key);
        if (row.kind === "bool")
            change(row.key, !v);
        else if (row.kind === "enum") {
            const all = Settings.rules[row.key].oneOf;
            change(row.key, all[(all.indexOf(v) + 1) % all.length]);
        } else if (row.kind === "text")
            list.itemAtIndex(selected - topCount)?.edit();
        else if ((row.kind === "list" || row.kind === "palette") && canOpen)
            openFile();
    }

    // Right: a group opens; a search result opens its group, the row
    // selected
    function forward(row: var): void {
        if (!row)
            return;
        if (row.kind === "group")
            openGroup(row.id);
        else if (groupId === "") {
            pendingKey = row.key;
            openGroup(row.groupId);
        }
    }

    // Ctrl+Left and Ctrl+Right: a number by its step, a choice to the one
    // before or after (no wrapping)
    function stepRow(row: var, steps: int): bool {
        if (!row || readOnly || Settings.schema.fileOnly.includes(row.key))
            return false;
        const v = Settings.valueAt(row.key);
        if (row.kind === "enum") {
            const all = Settings.rules[row.key].oneOf;
            const i = Math.max(0, Math.min(all.length - 1, all.indexOf(v) + steps));
            change(row.key, all[i]);
            return true;
        }
        if (row.kind !== "number")
            return false;
        const rule = Settings.rules[row.key];
        change(row.key, Steps.stepped(v, steps, row.step, rule.min ?? -Infinity, rule.max ?? Infinity));
        return true;
    }

    // A number entry's step: its Key's step, else 1 (a whole number: the
    // settings docs check wants a number key to have one or the other)
    function stepOf(entry: var): real {
        return entry.step > 0 ? entry.step : 1;
    }

    // The panel's own keys, before the search field's: the key help (F1,
    // or "?" on the empty field), Ctrl+R, Ctrl+C (read-only), Ctrl+Left and
    // Ctrl+Right
    function keys(event: var): bool {
        if (help.keys(event, query === ""))
            return true;
        if (!(event.modifiers & Qt.ControlModifier))
            return false;
        const row = results[selected];
        if (event.key === Qt.Key_R) {
            reset(row);
            return true;
        }
        if (event.key === Qt.Key_C && readOnly && row && row.kind !== "group") {
            copy(row);
            return true;
        }
        if (event.key === Qt.Key_Left || event.key === Qt.Key_Right)
            return stepRow(row, event.key === Qt.Key_Left ? -1 : 1);
        return false;
    }

    field: search
    listBox: list
    count: results.length
    above: [lockLine, saveLine]
    escRule: Settings.valueAt("launcher.escape") ?? "clear"
    // Esc on the empty field in a group goes back to the groups first
    beforeCancel: () => {
        if (root.groupId === "" || root.query !== "")
            return false;
        root.back();
        return true;
    }
    wantsKeyboard: true
    onActiveChanged: {
        if (active) {
            help.open = false;
            refused = null;
            groupId = "";
            pendingKey = "";
            selected = 0;
            search.reset();
            list.positionViewAtBeginning();
            if (probeFile)
                fileCheck.run();
        } else {
            Settings.flush();
        }
    }
    // Typing starts at the top
    onQueryChanged: {
        selected = 0;
        list.positionViewAtBeginning();
    }

    Job {
        id: fileCheck

        command: ["sh", "-c", 'if [ -e "$1" ]; then if [ -w "$1" ]; then echo rw; else echo ro; fi; else echo none; fi', "sh", Settings.path]
        onFinished: (code, out) => root.fileState = code === 0 ? out.trim() : "none"
    }

    Connections {
        target: Settings

        function onFileChanged(): void {
            if (root.active && root.probeFile)
                fileCheck.run();
        }
    }

    Field {
        id: search

        glyph: root.groupId === "" ? Icons.search : ""
        chip: root.current ? root.current.title : ""
        underline: true
        listKeys: true
        backOnLeft: root.groupId !== ""
        backOnEmpty: root.groupId !== ""
        placeholder: root.current ? `Search ${root.current.title}` : "Search settings"
        keyFilter: event => root.keys(event)
        onAccepted: root.activate(root.results[root.selected])
        onForward: root.forward(root.results[root.selected])
        onBack: root.back()
    }

    RowLayout {
        id: lockLine

        Layout.fillWidth: true
        visible: root.readOnly && !root.helpOpen
        spacing: Theme.gap

        Icon {
            Layout.preferredWidth: Theme.iconSmall
            Layout.preferredHeight: Theme.iconSmall
            path: Icons.lock
            color: Theme.inkMuted
        }

        Label {
            Layout.fillWidth: true
            text: root.lockText
            color: Theme.inkMuted
            font.pixelSize: Theme.smallFontSize
            elide: Text.ElideRight
        }
    }

    Label {
        id: saveLine

        Layout.fillWidth: true
        visible: Settings.saveError !== "" && !root.helpOpen
        text: `Couldn't save: ${Settings.saveError}; the change holds until the shell restarts`
        color: Theme.warn
        font.pixelSize: Theme.smallFontSize
        elide: Text.ElideMiddle
    }

    KeyHelp {
        id: help

        rows: root.keyList
    }

    EmptyState {
        visible: root.results.length === 0 && !root.helpOpen
        text: "No setting matches"
    }

    ListBox {
        id: list

        values: root.results
        room: root.listRoom
        visible: root.results.length > 0 && !root.helpOpen

        HoverSelect {
            listView: list
            onPicked: index => root.selected = index + root.topCount
        }

        delegate: SettingsRow {
            width: list.width
            view: root
            selected: index + root.topCount === root.selected
        }
    }
}
