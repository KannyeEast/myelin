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

// Launcher: type to search apps (best match first; an empty field lists the
// most launched), Enter starts the selected one and closes the island.
// Up/Down, Ctrl+N/Ctrl+P and PageUp/PageDown move; Right (or a click on ›)
// lists the app's actions ("New private window"), Left or Esc goes back.
// "=" starts a calculation (Enter copies the result), "$" a command to run;
// Shift+Enter runs the typed text as a command (launcher.calculator,
// launcher.run). Tab switches the mode by rewriting that prefix: apps, then
// calculator, then command, then apps (Shift+Tab backwards; modes turned off
// are skipped). launcher.tab "next" makes Tab/Shift+Tab move instead; in an
// app's actions they always move.
PanelView {
    id: root

    readonly property var config: Settings.launcher
    readonly property string query: search.text
    readonly property bool calcMode: config.calculator !== "off" && query.startsWith("=")
    readonly property bool runMode: config.run && query.startsWith("$")
    readonly property string calcText: calcMode ? query.substring(1).trim() : ""
    readonly property string runText: runMode ? query.substring(1).trim() : ""

    // The modes Tab steps through, in order: "apps" (no prefix), "calc" (=),
    // "run" ($); only the ones turned on
    readonly property var modes: ["apps"].concat(config.calculator !== "off" ? ["calc"] : [], config.run ? ["run"] : [])
    readonly property var prefixes: ({
            apps: "",
            calc: "=",
            run: "$"
        })

    readonly property var apps: calcMode || runMode ? [] : Apps.search(query)
    // "auto": a calculation typed without the prefix shows its result first
    readonly property var autoCalc: !calcMode && !runMode && config.calculator === "auto" && Calculator.looksLikeMath(query) ? Calculator.evaluate(query) : null

    // The app whose actions are listed instead of the results, else null
    property var actionsOf: null
    readonly property var actionRows: actionsOf ? actionsOf.actions.map(a => ({
                kind: "action",
                app: actionsOf,
                action: a
            })) : []

    // The rows that aren't apps; always the same objects, so the list keeps
    // their delegates while typing
    readonly property var calcRow: ({
            kind: "calc"
        })
    readonly property var autoRow: ({
            kind: "auto"
        })
    readonly property var runRow: ({
            kind: "run"
        })

    // What the list shows. Apps are Apps' own items (no `kind`).
    readonly property var rows: {
        if (actionsOf)
            return actionRows;
        if (calcMode)
            return calcText === "" ? [] : [calcRow];
        if (runMode)
            return runText === "" ? [] : [runRow];
        return autoCalc ? [autoRow].concat(apps) : apps;
    }
    property int selected: 0

    // Height for the list: the panel's maximum less the search field and the
    // label over the actions, one gap each
    readonly property real listRoom: Theme.panelMaxHeight - 2 * padding - search.implicitHeight - spacing - (actionsLabel.visible ? actionsLabel.implicitHeight + spacing : 0)

    function kindOf(row: var): string {
        return row.kind ?? "app";
    }

    function select(index: int): void {
        if (rows.length === 0)
            return;
        selected = Math.max(0, Math.min(rows.length - 1, index));
        list.positionViewAtIndex(selected, ListView.Contain);
    }

    // Rows that fit the list's height, for PageUp/PageDown
    function pageRows(): int {
        const row = list.itemAtIndex(selected);
        const h = row ? row.height + list.spacing : Theme.rowHeight;
        return Math.max(1, Math.floor(list.height / h));
    }

    function openActions(item: var): void {
        if (!item || kindOf(item) !== "app" || item.actions.length === 0)
            return;
        actionsOf = item;
        select(0);
    }

    // Back from the actions to the results, on the app they belong to
    function closeActions(): void {
        const app = actionsOf;
        actionsOf = null;
        select(rows.indexOf(app));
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
            const result = kind === "calc" ? Calculator.result : autoCalc.text;
            if (result === "")
                return;
            // Before close(): the island still has the keyboard
            Clipboard.copyText(result);
            IslandState.close();
        }
    }

    // Shift+Enter: the typed text as a command, with or without the $
    function runTyped(): void {
        if (!config.run)
            return;
        const cmd = query.replace(/^\$/, "").trim();
        if (cmd === "")
            return;
        IslandState.close();
        Apps.runCommand(cmd);
    }

    // Tab and Shift+Tab under launcher.tab "mode": the next or previous mode,
    // keeping what is typed after the prefix. Taken even when apps is the only
    // mode, so they never move the selection there. In an app's actions they
    // stay with the search field and move like Down/Up. Ctrl+Tab is the
    // island's (the next panel).
    function keys(event: var): bool {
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
        const current = calcMode ? "calc" : runMode ? "run" : "apps";
        const text = current === "apps" ? query : query.substring(1);
        const next = modes[(modes.indexOf(current) + step + modes.length) % modes.length];
        search.setText(prefixes[next] + text);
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
            search.reset();
        }
    }
    // Typing goes back to the results
    onQueryChanged: actionsOf = null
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
        // The other modes, while Tab switches to them
        placeholder: root.config.tab === "mode" && root.modes.length > 1 ? "Search apps · Tab: " + root.modes.slice(1).map(m => root.prefixes[m] + " " + m).join(", ") : "Search apps"
        glyph: root.calcMode ? Icons.equal : root.runMode ? Icons.dollarSign : Icons.search
        glyphLit: root.calcMode || root.runMode
        countText: root.actionsOf ? "" : root.calcMode || root.runMode ? "" : root.apps.length + " / " + Apps.entries.length
        backOnLeft: root.actionsOf !== null
        keyFilter: event => root.keys(event)
        onMoved: delta => root.select(root.selected + delta)
        onPaged: delta => root.select(root.selected + delta * root.pageRows())
        onAccepted: root.activate(root.rows[root.selected])
        onShiftAccepted: root.runTyped()
        onForward: root.openActions(root.rows[root.selected])
        onBack: root.closeActions()
        onCancelled: root.actionsOf ? root.closeActions() : IslandState.close()
    }

    Section {
        id: actionsLabel

        visible: root.actionsOf !== null
        first: true
        title: root.actionsOf ? root.actionsOf.name : ""
    }

    ListView {
        id: list

        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(contentHeight, root.listRoom)
        clip: true
        spacing: Theme.rowGap
        boundsBehavior: Flickable.StopAtBounds
        currentIndex: root.selected

        // The rows are stable objects: compared by identity, a row stays
        // while the query changes and only moves
        model: ScriptModel {
            values: root.rows
            comparisonMode: ObjectComparison.Identity
        }

        ScrollFade {
            flick: list
        }

        delegate: ItemRow {
            id: row

            required property var modelData
            required property int index

            readonly property string kind: root.kindOf(modelData)
            readonly property bool hasAppActions: kind === "app" && modelData.actions.length > 0
            readonly property string hint: kind === "app" ? modelData.generic : kind === "calc" && Calculator.result !== "" || kind === "auto" && (root.autoCalc?.ok ?? false) ? "Enter copies" : ""

            width: list.width
            selected: index === root.selected
            // A calculation still running or failed
            muted: kind === "calc" && Calculator.result === "" || kind === "auto" && !(root.autoCalc?.ok ?? false)
            // A command or a calculation: code, in the mono font
            mono: kind === "run" || kind === "calc" || kind === "auto"
            title: {
                switch (kind) {
                case "app":
                    return modelData.name;
                case "action":
                    return modelData.action.name;
                case "run":
                    return "Run: " + root.runText;
                case "auto":
                    return root.autoCalc ? root.autoCalc.ok ? root.autoCalc.text : root.autoCalc.error : "";
                default:
                    return Calculator.result !== "" ? Calculator.result : Calculator.pending ? "…" : Calculator.error;
                }
            }
            onClicked: root.activate(modelData)

            lead: Item {
                implicitWidth: Theme.appIconSize
                implicitHeight: Theme.appIconSize

                IconImage {
                    anchors.fill: parent
                    visible: row.kind === "app" || row.kind === "action"
                    asynchronous: true
                    source: row.kind === "app" ? root.iconSource(row.modelData.icon) : row.kind === "action" ? root.iconSource(row.modelData.action.icon || row.modelData.app.icon) : ""
                }

                // The field's glyph for the mode: = calculator, $ command
                Icon {
                    anchors.centerIn: parent
                    visible: !(row.kind === "app" || row.kind === "action")
                    path: row.kind === "run" ? Icons.dollarSign : Icons.equal
                    color: Theme.accentInk
                }
            }

            trailing: [
                // An app's generic name, or a key hint ("Enter copies")
                Label {
                    visible: text !== ""
                    color: Theme.inkMuted
                    mono: row.kind !== "app"
                    font.pixelSize: Theme.smallFontSize
                    textFormat: Text.PlainText
                    text: row.hint
                },
                // The app's actions; Right does the same
                IconButton {
                    visible: row.hasAppActions
                    icon: Icons.chevronRight
                    name: "Actions"
                    onClicked: root.openActions(row.modelData)
                }
            ]
        }
    }
}
