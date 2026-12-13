pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets

import qs.controls
import qs.island
import qs.patterns
import qs.services
import qs.theme
import qs.widgets

// Launcher: one field in three modes, the glyph at its start says which:
// apps (search), calculator (=) and command (a prompt). Typing searches the
// apps (best match first, matched letters lit; an empty field lists them by
// frecency), Enter starts the selected one and closes the island,
// Shift+Enter starts it on a new empty workspace (launcher.shiftEnter "run":
// runs the typed text as a command instead). "=" or "$" typed first switches
// to the calculator or the command mode and is not kept in the text;
// Backspace on the empty field goes back to apps. Tab steps through the
// modes keeping the text (Shift+Tab backwards; modes turned off are
// skipped); launcher.tab "next" makes Tab/Shift+Tab move instead. Up/Down
// (wrapping round), Ctrl+J/Ctrl+K, Ctrl+N/Ctrl+P and PageUp/PageDown move;
// the pointer selects a row once it moves (HoverSelect). Right (or a click
// on ›) lists the app's actions: the app's name moves into the field as a
// back chip, typing filters the actions, Left or Backspace on the empty
// filter (or the chip, or Esc) goes back to the results as they were. The
// calculator shows one row, Enter copies the result (the row flashes), then
// the island closes; Shift+Enter copies and keeps it open. "auto"
// (launcher.calculator) puts a calculation typed in the app search on top
// of the apps. The command mode shows the command, Enter runs it,
// Shift+Enter runs it in launcher.terminal; on an empty field it lists the
// commands run before (Recent), Enter runs the selected one. Esc empties
// the field, on an empty one closes (launcher.escape "close": closes at
// once); in an app's actions it goes back first. F1, or "?" on the empty
// app search, shows the keys (KeyHelp, from `keyList`); any key closes it.
PanelView {
    id: root

    readonly property var config: Settings.launcher
    readonly property string query: search.text

    // The field's mode: "apps", "calc" or "run"
    property string mode: "apps"
    readonly property bool calcMode: mode === "calc" && config.calculator !== "off"
    readonly property bool runMode: mode === "run" && config.run
    // The mode in effect (one turned off while open counts as apps)
    readonly property string current: calcMode ? "calc" : runMode ? "run" : "apps"
    readonly property string calcText: calcMode ? query.trim() : ""
    readonly property string runText: runMode ? query.trim() : ""

    // The modes Tab steps through, in order; only the ones turned on
    readonly property var modes: ["apps"].concat(config.calculator !== "off" ? ["calc"] : [], config.run ? ["run"] : [])

    // The app whose actions are listed instead of the results, else null;
    // its action rows (made once, so the list keeps them while filtering);
    // the results' query and selected app, back on leaving the actions
    property var actionsOf: null
    property var actionItems: []
    property var saved: null

    readonly property var apps: current !== "apps" || actionsOf ? [] : Apps.search(query)
    // The command mode's empty field lists the commands run before, newest
    // first (the history: AppUsage)
    readonly property bool recentShown: runMode && runText === ""
    readonly property var recentRows: recentShown ? Apps.commands.map(c => ({
                    kind: "recent",
                    command: c
                })) : []
    // "auto": a calculation typed in the app search gets the top row
    readonly property var autoCalc: current === "apps" && !actionsOf && config.calculator === "auto" && Calculator.looksLikeMath(query) ? Calculator.evaluate(query) : null

    // The row above the list, "" for none: "calc" (the calculator's
    // result), "auto" (a calculation in the app search), "run" (the command)
    readonly property string topKind: calcMode ? (calcText !== "" ? "calc" : "") : runMode ? (runText !== "" ? "run" : "") : autoCalc ? "auto" : ""
    // The top rows as rows (always the same objects)
    readonly property var topRows: ({
            calc: {
                kind: "calc"
            },
            auto: {
                kind: "auto"
            },
            run: {
                kind: "run"
            }
        })
    readonly property int offset: topKind !== "" ? 1 : 0

    // What the list shows: apps (Apps' own items, no `kind`), the actions
    // matching the filter or the Recent commands
    readonly property var listRows: {
        if (actionsOf) {
            const shown = Apps.actionsMatching(actionsOf, query);
            return actionItems.filter(r => shown.includes(r.action));
        }
        return recentShown ? recentRows : apps;
    }
    // Every row Enter and the arrows reach: the top row, then the list's
    readonly property var rows: (topKind !== "" ? [topRows[topKind]] : []).concat(listRows)
    property int selected: 0

    // The calculator's Shift+Enter: the row flashes, the island stays
    property bool keepAfterFlash: false

    // The key help shows in place of the rows
    property bool helpOpen: false

    // The keys and what they do in the app search, an app's actions, the
    // calculator and the command mode ("": nothing there; no `actions`: as
    // in the app search), following the settings that change them; the key
    // help lists the current mode's. Read with the key handling below
    // (Field and this view's functions), which it describes.
    readonly property var keyList: {
        const modeTab = config.tab === "mode";
        const nextMode = modeTab && modes.length > 1 ? "The next or previous mode" : "";
        const esc = config.escape === "clear" ? "Clear the field; close when empty" : "Close";
        const newWorkspace = config.shiftEnter === "workspace";
        return [
            {
                keys: "↑ ↓ · Ctrl+J/K",
                apps: "Move the selection",
                calc: "",
                run: "Move through Recent"
            },
            {
                keys: "PgUp · PgDn",
                apps: "Move by a page",
                calc: "",
                run: "Move by a page"
            },
            {
                keys: "Enter",
                apps: "Open, then close",
                actions: "Run the action, then close",
                calc: "Copy the result, then close",
                run: "Run, then close"
            },
            {
                keys: "Shift+Enter",
                apps: newWorkspace ? "Open on a new workspace" : config.run ? "Run the text as a command" : "",
                actions: newWorkspace ? "Run the action on a new workspace" : "",
                calc: "Copy the result, keep the panel",
                run: "Run in a terminal"
            },
            {
                keys: "→ · ›",
                apps: "The app's actions",
                actions: "",
                calc: "",
                run: ""
            },
            {
                keys: "← · Backspace",
                apps: "",
                actions: "Back to the apps",
                calc: "Back to the app search",
                run: "Back to the app search"
            },
            {
                keys: "= first",
                apps: config.calculator !== "off" ? "Calculate" : "",
                actions: "",
                calc: "",
                run: ""
            },
            {
                keys: "$ first",
                apps: config.run ? "Run a command" : "",
                actions: "",
                calc: "",
                run: ""
            },
            {
                keys: "Tab · Shift+Tab",
                apps: modeTab ? nextMode : "Move the selection",
                actions: "Move the selection",
                calc: nextMode,
                run: modeTab ? nextMode : "Move the selection"
            },
            {
                keys: "Esc",
                apps: esc,
                actions: "Back to the apps",
                calc: esc,
                run: esc
            },
            {
                keys: "F1 · ?",
                apps: "These keys",
                actions: "",
                calc: "",
                run: ""
            },
            {
                keys: "F1",
                apps: "",
                actions: "These keys",
                calc: "These keys",
                run: "These keys"
            }
        ];
    }
    readonly property string helpMode: actionsOf ? "actions" : current
    readonly property var helpRows: keyList.map(k => ({
                keys: k.keys,
                text: k[helpMode] ?? k.apps
            })).filter(r => r.text !== "")

    // The top row's look: its text, muted (no result yet, or none), a qalc
    // answer, and the result Enter copies ("" for none)
    readonly property string calcResult: topKind === "calc" ? Calculator.result : topKind === "auto" && autoCalc.ok ? autoCalc.text : ""
    readonly property string topText: {
        switch (topKind) {
        case "calc":
            return Calculator.result !== "" ? Calculator.result : Calculator.waiting ? "…" : Calculator.pending ? "" : Calculator.error;
        case "auto":
            return autoCalc.ok ? autoCalc.text : autoCalc.error;
        case "run":
            return runText;
        default:
            return "";
        }
    }

    // Height for the list: the panel's maximum less the field and the top
    // row with its label, one gap each; and launcher.rows one-line rows
    readonly property real listRoom: Theme.panelMaxHeight - 2 * padding - search.implicitHeight - spacing - (topRow.visible ? topRow.implicitHeight + spacing : 0) - (listLabel.visible ? listLabel.implicitHeight + spacing : 0)
    readonly property real rowsRoom: config.rows * (Theme.rowHeight + Theme.rowGap) - Theme.rowGap

    function kindOf(row: var): string {
        return row.kind ?? "app";
    }

    function select(index: int): void {
        if (rows.length === 0)
            return;
        selected = Math.max(0, Math.min(rows.length - 1, index));
        if (selected >= offset)
            list.positionViewAtIndex(selected - offset, ListView.Contain);
    }

    // Up/Down (`wraps`) go round from the last row to the first and back;
    // the other keys stop at the ends
    function move(delta: int, wraps: bool): void {
        const n = rows.length;
        if (n === 0)
            return;
        select(wraps ? ((selected + delta) % n + n) % n : selected + delta);
    }

    // Rows that fit the list's height, for PageUp/PageDown
    function pageRows(): int {
        const row = list.itemAtIndex(Math.max(0, selected - offset));
        const h = row ? row.height + list.spacing : Theme.rowHeight;
        return Math.max(1, Math.floor(list.height / h));
    }

    function openActions(item: var): void {
        if (!item || kindOf(item) !== "app" || item.actions.length === 0)
            return;
        saved = {
            query: query,
            app: item
        };
        actionItems = item.actions.map(a => ({
                    kind: "action",
                    app: item,
                    action: a
                }));
        actionsOf = item;
        search.setText("");
        select(0);
    }

    // Back from the actions to the results as they were: the query and the
    // app they belong to selected
    function closeActions(): void {
        const back = saved;
        actionsOf = null;
        saved = null;
        actionItems = [];
        search.setText(back.query);
        // By id: a rescan meanwhile makes new item objects
        select(Math.max(0, rows.findIndex(r => kindOf(r) === "app" && r.id === back.app.id)));
    }

    // Left, Backspace on the empty field, the back chip: out of the actions,
    // else back to the app search
    function back(): void {
        if (actionsOf)
            closeActions();
        else
            mode = "apps";
    }

    // Enter, or with `shift` Shift+Enter, on a row. A launch comes after
    // close(): the close sends the keyboard focus back to the monitor a
    // keybind opened the island from, and niri opens a new window on the
    // focused monitor and workspace (launched first, it opened on the
    // island's). Shift+Enter on an app then focuses an empty workspace there
    // before the launch. The view stays as it is until the next open, so
    // row and query still hold after close().
    function activate(row: var, shift: bool): void {
        if (!row)
            return;
        const kind = kindOf(row);
        if (kind === "calc" || kind === "auto") {
            if (calcResult === "" || topRow.flashing)
                return;
            // Before close(): the island still has the keyboard. The row
            // flashes, then the island closes (topRow.onFlashed), unless
            // Shift+Enter keeps it.
            Clipboard.copyText(calcResult);
            keepAfterFlash = shift;
            topRow.flash();
            return;
        }
        IslandState.close();
        if (kind === "run" || kind === "recent") {
            // The text as typed: one with a leading space stays out of Recent
            Apps.runCommand(kind === "run" ? query : row.command, shift);
            return;
        }
        if (shift)
            Compositor.focusEmptyWorkspace();
        if (kind === "app")
            Apps.launch(row);
        else
            Apps.launchAction(row.app, row.action);
    }

    // Shift+Enter: launcher.shiftEnter "run" keeps the earlier way in the
    // app search (the typed text as a command); else the selected row's
    // Shift+Enter
    function shiftActivate(): void {
        if (config.shiftEnter === "run" && current === "apps") {
            runTyped();
            return;
        }
        activate(rows[selected], true);
    }

    // The typed text as a command (not an actions filter)
    function runTyped(): void {
        if (!config.run || actionsOf || query.trim() === "")
            return;
        IslandState.close();
        Apps.runCommand(query, false);
    }

    // Esc: out of the actions first; then (launcher.escape "clear") the
    // text goes, and on an empty field the island closes
    function cancel(): void {
        if (actionsOf)
            closeActions();
        else if (config.escape === "clear" && query !== "")
            search.setText("");
        else
            IslandState.close();
    }

    // Tab and Shift+Tab under launcher.tab "mode": the next or previous mode,
    // keeping the text. Taken even when apps is the only mode, so they never
    // move the selection there. In an app's actions they stay with the
    // search field and move like Down/Up. Ctrl+Tab is the island's (the next
    // panel).
    function keys(event: var): bool {
        // A key queued behind a typed "=" or "$" acts on the switched mode
        switchOnText();
        // F1, or "?" on the empty app search: the key help. While it shows,
        // any key closes it; a key that types goes on into the field.
        const help = event.key === Qt.Key_F1 || event.text === "?" && current === "apps" && !actionsOf && query === "";
        if (helpOpen) {
            helpOpen = false;
            return help || event.text === "" || event.text < " " || (event.modifiers & Qt.ControlModifier) !== 0;
        }
        if (help) {
            helpOpen = true;
            return true;
        }
        if (config.tab !== "mode" || actionsOf !== null || event.modifiers & Qt.ControlModifier)
            return false;
        if (event.key !== Qt.Key_Tab && event.key !== Qt.Key_Backtab)
            return false;
        stepMode(event.key === Qt.Key_Backtab ? -1 : 1);
        return true;
    }

    function stepMode(step: int): void {
        if (modes.length < 2)
            return;
        mode = modes[(modes.indexOf(current) + step + modes.length) % modes.length];
    }

    // "=" or "$" typed (or pasted) first in the app search: that mode, the
    // character dropped from the text. Called on the next turn of the event
    // loop (before anything is drawn): text set from inside onQueryChanged
    // never reaches `query`, which would keep the "=". The mode changes
    // first, so the text change this makes finds the field out of the app
    // search (a pasted "=$5" switches once).
    function switchOnText(): void {
        if (actionsOf || current !== "apps")
            return;
        const first = query.charAt(0);
        const next = first === "=" && config.calculator !== "off" ? "calc" : first === "$" && config.run ? "run" : "";
        if (next === "")
            return;
        mode = next;
        search.setText(query.substring(1));
    }

    function iconSource(icon: string): string {
        if (icon.startsWith("/"))
            return "file://" + icon;
        return Quickshell.iconPath(icon !== "" ? icon : "application-x-executable", "application-x-executable");
    }

    wantsKeyboard: true
    onActiveChanged: {
        if (active) {
            actionsOf = null;
            actionItems = [];
            saved = null;
            helpOpen = false;
            mode = "apps";
            search.reset();
        }
    }
    onQueryChanged: {
        helpOpen = false;
        Qt.callLater(switchOnText);
    }
    onRowsChanged: {
        selected = 0;
        list.positionViewAtBeginning();
    }

    // The calculator works only while its row can show
    Binding {
        target: Calculator
        property: "expression"
        value: root.active && root.calcMode ? root.calcText : ""
    }

    Field {
        id: search

        underline: true
        listKeys: true
        placeholder: root.actionsOf ? "Filter actions" : root.current === "calc" ? "Calculate" : root.current === "run" ? "Run a command" : "Search apps"
        glyph: root.current === "calc" ? Icons.equal : root.current === "run" ? Icons.terminal : Icons.search
        glyphLit: root.current !== "apps"
        chip: root.actionsOf ? root.actionsOf.name : ""
        backOnLeft: root.actionsOf !== null
        backOnEmpty: root.actionsOf !== null || root.current !== "apps"
        keyFilter: event => root.keys(event)
        onMoved: (delta, wraps) => root.move(delta, wraps)
        onPaged: delta => root.select(root.selected + delta * root.pageRows())
        onAccepted: root.activate(root.rows[root.selected], false)
        onShiftAccepted: root.shiftActivate()
        onForward: root.openActions(root.rows[root.selected])
        onBack: root.back()
        onCancelled: root.cancel()
    }

    KeyHelp {
        visible: root.helpOpen
        rows: root.helpRows
    }

    // The calculation or the command: one row over the list
    ItemRow {
        id: topRow

        visible: root.topKind !== "" && !root.helpOpen
        // Muted (no result yet, or none): nothing to take, no selection fill
        selected: root.selected === 0 && !muted
        muted: root.calcResult === "" && root.topKind !== "run"
        // A command or a calculation: code, in the mono font
        mono: true
        title: root.topText
        subtitle: root.topKind === "calc" && Calculator.viaQalc ? "via qalc" : ""
        onClicked: root.activate(root.rows[0], false)
        onFlashed: if (root.active && !root.keepAfterFlash)
            IslandState.close()

        lead: Item {
            implicitWidth: Theme.rowIconSize
            implicitHeight: Theme.rowIconSize

            Icon {
                anchors.centerIn: parent
                width: Theme.iconMedium
                height: Theme.iconMedium
                path: root.topKind === "run" ? Icons.terminal : Icons.equal
                color: topRow.ink
            }
        }

        // Copies the result, like Enter
        actions: IconButton {
            visible: root.calcResult !== ""
            icon: Icons.copy
            name: "Copy"
            onClicked: root.activate(root.rows[0], false)
        }
    }

    // Over the list: "Apps" under an "auto" calculation, "Recent" over the
    // commands run before
    Section {
        id: listLabel

        visible: !root.helpOpen && root.listRows.length > 0 && (root.topKind === "auto" || root.recentShown)
        title: root.recentShown ? "Recent" : "Apps"
    }

    EmptyState {
        visible: !root.helpOpen && root.listRows.length === 0 && root.topKind === "" && root.current === "apps" && root.query.trim() !== ""
        text: root.actionsOf ? "No actions match" : "No apps match"
    }

    ListView {
        id: list

        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(contentHeight, root.listRoom, root.rowsRoom)
        visible: count > 0 && !root.helpOpen
        clip: true
        spacing: Theme.rowGap
        boundsBehavior: Flickable.StopAtBounds
        currentIndex: root.selected - root.offset

        // The rows are stable objects: compared by identity, a row stays
        // while the query changes and only moves
        model: ScriptModel {
            values: root.listRows
            comparisonMode: ObjectComparison.Identity
        }

        ScrollFade {
            flick: list
        }

        HoverSelect {
            listView: list
            onPicked: index => root.selected = index + root.offset
        }

        delegate: ItemRow {
            id: row

            required property var modelData
            required property int index

            readonly property string kind: root.kindOf(modelData)
            readonly property bool isApp: kind === "app"
            // The letters the query lights (apps only)
            readonly property var lit: isApp ? Apps.ranges(modelData.keys, root.query) : null

            width: list.width
            selected: index + root.offset === root.selected
            title: kind === "action" ? modelData.action.name : kind === "recent" ? modelData.command : modelData.name
            titleMatches: lit ? lit.name : []
            detail: isApp ? modelData.generic : ""
            detailMatches: lit ? lit.generic : []
            // A command: code, in the mono font
            mono: kind === "recent"
            onClicked: root.activate(modelData, false)

            // The app's icon; a command the history glyph; an action row
            // keeps its place empty, so the actions line up with the app
            // names
            lead: Item {
                implicitWidth: Theme.rowIconSize
                implicitHeight: Theme.rowIconSize

                IconImage {
                    anchors.fill: parent
                    visible: row.isApp
                    asynchronous: true
                    source: row.isApp ? root.iconSource(row.modelData.icon) : ""
                }

                Icon {
                    anchors.centerIn: parent
                    visible: row.kind === "recent"
                    width: Theme.iconMedium
                    height: Theme.iconMedium
                    path: Icons.history
                    color: Theme.inkDim
                }
            }

            // The app's actions; Right does the same
            actions: IconButton {
                visible: row.isApp && row.modelData.actions.length > 0
                icon: Icons.chevronRight
                name: "Actions"
                onClicked: root.openActions(row.modelData)
            }
        }
    }
}
