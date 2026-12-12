pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.island
import qs.services
import qs.theme
import qs.widgets

// Clipboard: pinned entries, then the history, newest first; type to search
// (every word, any case). Enter (or a click) does clipboard.onPick: paste
// into the window below (default) or copy only; Shift+Enter does the other.
// Alt+P pins or unpins, Shift+Delete deletes the entry; hovering a row shows
// the same as buttons. Up/Down, Tab/Shift+Tab, Ctrl+N/Ctrl+P and
// PageUp/PageDown move. "Clear history" asks for a second click (within 3 s)
// and leaves pinned entries alone. Function now, look in the design pass.
PanelView {
    id: root

    readonly property var config: Settings.clipboard
    readonly property string query: search.text
    readonly property var results: Clipboard.search(query)
    property int selected: 0
    // The selected entry's key, so a refresh (a new copy, a pin) keeps the
    // selection on it
    property string selectedKey: ""
    property string lastQuery: ""
    property bool confirmClear: false
    readonly property bool paste: config.onPick === "paste"
    // The island's window has the keyboard (Clipboard waits for it to go
    // before it pastes)
    readonly property bool windowActive: Window.active

    // Height for the list: the panel's maximum less the search field and the
    // line under the list, one gap each
    readonly property real listRoom: Theme.panelMaxHeight - 2 * padding - search.implicitHeight - footer.implicitHeight - 2 * spacing

    function select(index: int): void {
        if (results.length === 0)
            return;
        selected = Math.max(0, Math.min(results.length - 1, index));
        selectedKey = results[selected].key;
        list.positionViewAtIndex(selected, ListView.Contain);
    }

    // Rows that fit the list's height, for PageUp/PageDown
    function pageRows(): int {
        const row = list.itemAtIndex(selected);
        const h = row ? row.height + list.spacing : 40;
        return Math.max(1, Math.floor(list.height / h));
    }

    // Copies (and with `withPaste` pastes) the entry; the island closes first,
    // so the keyboard goes back to a window for the paste: the one it was
    // taken from (Compositor.restoreTarget), else the one below
    function pick(entry: var, withPaste: bool): void {
        if (!entry)
            return;
        Clipboard.pick(entry, withPaste);
        IslandState.close();
    }

    function togglePin(entry: var): void {
        if (!entry)
            return;
        if (entry.db === "pinned")
            Clipboard.unpin(entry);
        else
            Clipboard.pin(entry);
    }

    // The panel's own keys, before the search field's
    function keys(event: var): bool {
        const alt = event.modifiers & Qt.AltModifier;
        const shift = event.modifiers & Qt.ShiftModifier;
        if (alt && event.key === Qt.Key_P) {
            togglePin(results[selected]);
            return true;
        }
        if (shift && event.key === Qt.Key_Delete) {
            if (results[selected])
                Clipboard.remove(results[selected]);
            return true;
        }
        return false;
    }

    function clearHistory(): void {
        if (!confirmClear) {
            confirmClear = true;
            confirmTimer.restart();
            return;
        }
        confirmClear = false;
        confirmTimer.stop();
        Clipboard.clearHistory();
    }

    wantsKeyboard: true
    onActiveChanged: {
        if (active) {
            confirmClear = false;
            search.reset();
        }
    }
    // Typing starts at the top; a refresh keeps the selected entry
    onResultsChanged: {
        let i = -1;
        if (search.text === lastQuery && selectedKey !== "")
            i = results.findIndex(e => e.key === selectedKey);
        lastQuery = search.text;
        if (i < 0) {
            i = 0;
            list.positionViewAtBeginning();
        }
        selected = Math.min(i, Math.max(0, results.length - 1));
        selectedKey = results.length > 0 ? results[selected].key : "";
    }

    Binding {
        target: Clipboard
        property: "viewing"
        value: root.active
    }

    Binding {
        target: Clipboard
        property: "islandFocused"
        value: root.windowActive
    }

    Timer {
        id: confirmTimer

        interval: 3000
        onTriggered: root.confirmClear = false
    }

    // Small clickable text in a row. The row checks `hovered` so a click here
    // doesn't also count as one on the row.
    component TextAction: Label {
        id: action

        readonly property bool hovered: actionHover.hovered

        signal clicked

        color: actionHover.hovered ? Theme.accent : Theme.inkDim
        font.pixelSize: Theme.smallFontSize

        HoverHandler {
            id: actionHover
        }

        TapHandler {
            onTapped: action.clicked()
        }
    }

    // An icon that acts on a click, sized like a TextAction's text
    component IconAction: Icon {
        id: iconAction

        readonly property bool hovered: iconActionHover.hovered

        signal clicked

        implicitWidth: Theme.smallFontSize
        implicitHeight: Theme.smallFontSize
        color: iconActionHover.hovered ? Theme.accent : Theme.inkDim

        HoverHandler {
            id: iconActionHover
            margin: 2
        }

        TapHandler {
            margin: 2
            onTapped: iconAction.clicked()
        }
    }

    SearchBox {
        id: search

        placeholder: "Search clipboard"
        countText: String(root.results.length)
        keyFilter: event => root.keys(event)
        onMoved: delta => root.select(root.selected + delta)
        onPaged: delta => root.select(root.selected + delta * root.pageRows())
        onAccepted: root.pick(root.results[root.selected], root.paste)
        onShiftAccepted: root.pick(root.results[root.selected], !root.paste)
        onCancelled: IslandState.close()
    }

    Label {
        Layout.leftMargin: 10
        visible: root.results.length === 0
        color: Theme.inkMuted
        font.pixelSize: Theme.smallFontSize
        text: root.query !== "" ? "No match" : root.config.watch ? "Nothing copied yet" : "Clipboard history is off (clipboard.watch)"
    }

    ListView {
        id: list

        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(contentHeight, root.listRoom)
        visible: root.results.length > 0
        clip: true
        spacing: 2
        boundsBehavior: Flickable.StopAtBounds
        currentIndex: root.selected

        // Entries keep their objects across refreshes while unchanged, so
        // their rows (and thumbnails) stay
        model: ScriptModel {
            values: root.results
            comparisonMode: ObjectComparison.Identity
        }

        delegate: Item {
            id: cell

            required property var modelData
            required property int index

            readonly property bool pinned: modelData.db === "pinned"
            // A label over the first pinned row, and over the first history
            // row when pinned ones are above it
            readonly property string section: index === 0 ? (pinned ? "PINNED" : "") : root.results[index - 1]?.db !== modelData.db ? "HISTORY" : ""
            readonly property string thumbnail: Clipboard.thumbnails[modelData.key] ?? ""
            readonly property bool actionHovered: pinAction.hovered || deleteAction.hovered

            width: list.width
            implicitHeight: column.implicitHeight

            Component.onCompleted: if (modelData.image)
                Clipboard.requestThumbnail(modelData)

            HoverHandler {
                id: cellHover
            }

            ColumnLayout {
                id: column

                width: parent.width
                spacing: 2

                SectionLabel {
                    Layout.leftMargin: 6
                    Layout.topMargin: cell.index > 0 ? 6 : 0
                    Layout.bottomMargin: 2
                    visible: cell.section !== ""
                    text: cell.section
                }

                ListRow {
                    selected: cell.index === root.selected
                    onClicked: if (!cell.actionHovered)
                        root.pick(cell.modelData, root.paste)

                    Image {
                        Layout.preferredHeight: 48
                        Layout.preferredWidth: Math.min(160, 48 * cell.modelData.w / Math.max(1, cell.modelData.h))
                        visible: cell.modelData.image
                        source: cell.thumbnail !== "" ? "file://" + cell.thumbnail : ""
                        // Decoded at twice the shown height, not the copy's
                        // full size
                        sourceSize.height: 96
                        asynchronous: true
                        fillMode: Image.PreserveAspectFit
                    }

                    Label {
                        Layout.fillWidth: true
                        maximumLineCount: 1
                        textFormat: Text.PlainText
                        text: cell.modelData.text
                        color: cell.modelData.image ? Theme.inkMuted : Theme.ink
                        font.pixelSize: cell.modelData.image ? Theme.smallFontSize : 13
                    }

                    // Pin marker; the actions take its place under the pointer
                    Label {
                        visible: cell.pinned && !cellHover.hovered
                        text: "pinned"
                        color: Theme.inkMuted
                        font.pixelSize: Theme.tinyFontSize
                    }

                    TextAction {
                        id: pinAction

                        visible: cellHover.hovered
                        text: cell.pinned ? "Unpin" : "Pin"
                        onClicked: root.togglePin(cell.modelData)
                    }

                    IconAction {
                        id: deleteAction

                        visible: cellHover.hovered
                        path: Icons.x
                        onClicked: Clipboard.remove(cell.modelData)
                    }
                }
            }
        }
    }

    RowLayout {
        id: footer

        Layout.fillWidth: true
        Layout.leftMargin: 10
        Layout.rightMargin: 10

        Label {
            Layout.fillWidth: true
            color: Theme.inkMuted
            font.pixelSize: Theme.tinyFontSize
            text: !root.config.watch ? "Not recording: clipboard.watch is off" : root.paste ? "Enter pastes · Shift+Enter copies · Alt+P pins · Shift+Del deletes" : "Enter copies · Shift+Enter pastes · Alt+P pins · Shift+Del deletes"
        }

        TextAction {
            visible: Clipboard.entries.length > 0
            text: root.confirmClear ? "Click again to clear" : "Clear history"
            color: root.confirmClear ? Theme.bad : hovered ? Theme.accent : Theme.inkDim
            onClicked: root.clearHistory()
        }
    }
}
