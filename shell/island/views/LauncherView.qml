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
// frecency), Enter starts the selected one and closes the island. "=" or "$"
// typed first switches to the calculator or the command mode and is not kept
// in the text; Backspace on the empty field goes back to apps. Tab steps
// through the modes keeping the text (Shift+Tab backwards; modes turned off
// are skipped); launcher.tab "next" makes Tab/Shift+Tab move instead.
// Up/Down, Ctrl+N/Ctrl+P and PageUp/PageDown move; the pointer selects a
// row once it moves (HoverSelect). Right (or a click on ›) lists the app's
// actions: the app's name moves into the field as a back chip, typing
// filters the actions, Left or Backspace on the empty filter (or the chip,
// or Esc) goes back to the results as they were. The calculator shows one
// row, Enter copies the result (the row flashes), then the island closes;
// "auto" (launcher.calculator) puts a calculation typed in the app search
// on top of the apps. The command mode shows the command, Enter runs it;
// Shift+Enter runs the typed text as a command (launcher.run).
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

    // What the list shows: apps (Apps' own items, no `kind`) or the
    // actions matching the filter
    readonly property var listRows: {
        if (actionsOf) {
            const shown = Apps.actionsMatching(actionsOf, query);
            return actionItems.filter(r => shown.includes(r.action));
        }
        return apps;
    }
    // Every row Enter and the arrows reach: the top row, then the list's
    readonly property var rows: (topKind !== "" ? [topRows[topKind]] : []).concat(listRows)
    property int selected: 0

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
    readonly property real listRoom: Theme.panelMaxHeight - 2 * padding - search.implicitHeight - spacing - (topRow.visible ? topRow.implicitHeight + spacing : 0) - (appsLabel.visible ? appsLabel.implicitHeight + spacing : 0)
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

    // A launch comes after close(): the close sends the keyboard focus back
    // to the monitor a keybind opened the island from, and niri opens a new
    // window on the focused monitor (launched first, it opened on the
    // island's). The view stays as it is until the next open, so row and
    // runText still hold after close().
    function activate(row: var): void {
        if (!row)
            return;
        const kind = kindOf(row);
        if (kind === "app") {
            IslandState.close();
            Apps.launch(row);
        } else if (kind === "action") {
            IslandState.close();
            Apps.launchAction(row.app, row.action);
        } else if (kind === "run") {
            IslandState.close();
            Apps.runCommand(runText);
        } else {
            if (calcResult === "" || topRow.flashing)
                return;
            // Before close(): the island still has the keyboard. The row
            // flashes, then the island closes (topRow.onFlashed).
            Clipboard.copyText(calcResult);
            topRow.flash();
        }
    }

    // Shift+Enter: the typed text as a command (not a calculation, not an
    // actions filter)
    function runTyped(): void {
        if (!config.run || current === "calc" || actionsOf)
            return;
        const cmd = query.trim();
        if (cmd === "")
            return;
        IslandState.close();
        Apps.runCommand(cmd);
    }

    // Tab and Shift+Tab under launcher.tab "mode": the next or previous mode,
    // keeping the text. Taken even when apps is the only mode, so they never
    // move the selection there. In an app's actions they stay with the
    // search field and move like Down/Up. Ctrl+Tab is the island's (the next
    // panel).
    function keys(event: var): bool {
        // A key queued behind a typed "=" or "$" acts on the switched mode
        switchOnText();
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
            mode = "apps";
            search.reset();
        }
    }
    onQueryChanged: Qt.callLater(switchOnText)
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
        onMoved: delta => root.select(root.selected + delta)
        onPaged: delta => root.select(root.selected + delta * root.pageRows())
        onAccepted: root.activate(root.rows[root.selected])
        onShiftAccepted: root.runTyped()
        onForward: root.openActions(root.rows[root.selected])
        onBack: root.back()
        onCancelled: root.actionsOf ? root.closeActions() : IslandState.close()
    }

    // The calculation or the command: one row over the list
    ItemRow {
        id: topRow

        visible: root.topKind !== ""
        // Muted (no result yet, or none): nothing to take, no selection fill
        selected: root.selected === 0 && !muted
        muted: root.calcResult === "" && root.topKind !== "run"
        // A command or a calculation: code, in the mono font
        mono: true
        title: root.topText
        subtitle: root.topKind === "calc" && Calculator.viaQalc ? "via qalc" : ""
        onClicked: root.activate(root.rows[0])
        onFlashed: if (root.active)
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
            onClicked: root.activate(root.rows[0])
        }
    }

    Section {
        id: appsLabel

        visible: root.topKind === "auto" && root.apps.length > 0
        title: "Apps"
    }

    EmptyState {
        visible: root.listRows.length === 0 && root.topKind === "" && root.current === "apps" && root.query.trim() !== ""
        text: root.actionsOf ? "No actions match" : "No apps match"
    }

    ListView {
        id: list

        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(contentHeight, root.listRoom, root.rowsRoom)
        visible: count > 0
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

            readonly property bool isAction: root.kindOf(modelData) === "action"
            // The letters the query lights (apps only)
            readonly property var lit: isAction ? null : Apps.ranges(modelData.keys, root.query)

            width: list.width
            selected: index + root.offset === root.selected
            title: isAction ? modelData.action.name : modelData.name
            titleMatches: lit ? lit.name : []
            detail: isAction ? "" : modelData.generic
            detailMatches: lit ? lit.generic : []
            onClicked: root.activate(modelData)

            // The app's icon; an action row keeps its place empty, so the
            // actions line up with the app names
            lead: Item {
                implicitWidth: Theme.rowIconSize
                implicitHeight: Theme.rowIconSize

                IconImage {
                    anchors.fill: parent
                    visible: !row.isAction
                    asynchronous: true
                    source: row.isAction ? "" : root.iconSource(row.modelData.icon)
                }
            }

            // The app's actions; Right does the same
            actions: IconButton {
                visible: !row.isAction && row.modelData.actions.length > 0
                icon: Icons.chevronRight
                name: "Actions"
                onClicked: root.openActions(row.modelData)
            }
        }
    }
}
