pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.controls
import qs.island
import qs.patterns
import qs.services
import qs.theme
import qs.widgets

// Clipboard: pinned entries, then the history, newest first; type to search
// (every word, any case, accents ignored; the section labels drop and the
// matched letters light). Each row's lead slot shows its kind: a link or file
// glyph, a colour's swatch, an image's thumbnail, an image too large to keep
// (muted, its type and size on the right); plain text leaves it empty. The
// selected row opens: its text to three lines, an image to a big picture
// with its caption. Enter (or a click) does clipboard.onPick: paste into the
// window below (default) or copy only; Shift+Enter does the other. Alt+P
// pins or unpins, Shift+Delete deletes the entry; the pointer on a row shows
// Pin (Unpin) and Remove as buttons. Up/Down, Tab/Shift+Tab, Ctrl+J/Ctrl+K,
// Ctrl+N/Ctrl+P and PageUp/PageDown move. The trash at the field's end
// clears the history: the first click arms it ("Clear history?" for 2 s),
// the second clears; pinned entries stay. "Not recording" in the field while
// clipboard.watch is off and entries are kept (none: "Clipboard history is
// off" in the list's place).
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
    readonly property bool paste: config.onPick === "paste"
    // The island's window has the keyboard (Clipboard waits for it to go
    // before it pastes)
    readonly property bool windowActive: Window.active

    // Height for the list: the panel's maximum less the search field and a gap
    readonly property real listRoom: Theme.panelMaxHeight - 2 * padding - search.implicitHeight - spacing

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
        const h = row ? row.height + list.spacing : Theme.rowHeight;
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

    // The first click on the trash: it asks for a second one
    function armClear(): void {
        trash.armed = true;
    }

    wantsKeyboard: true
    onActiveChanged: {
        if (active) {
            trash.armed = false;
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

    Field {
        id: search

        glyph: Icons.search
        underline: true
        listKeys: true
        placeholder: "Search clipboard"
        // Over kept entries only; with none the list says the history is off
        note: !root.config.watch && Clipboard.entries.length + Clipboard.pinned.length > 0 ? "Not recording" : ""
        keyFilter: event => root.keys(event)
        onMoved: delta => root.select(root.selected + delta)
        onPaged: delta => root.select(root.selected + delta * root.pageRows())
        onAccepted: root.pick(root.results[root.selected], root.paste)
        onShiftAccepted: root.pick(root.results[root.selected], !root.paste)
        onCancelled: IslandState.close()

        // Gone while the history is empty (pinned entries stay anyway)
        trailing: IconButton {
            id: trash

            visible: Clipboard.entries.length > 0
            icon: Icons.trash2
            name: "Clear history"
            confirm: true
            confirmText: "Clear history?"
            onClicked: Clipboard.clearHistory()
        }
    }

    EmptyState {
        visible: root.results.length === 0
        text: root.query !== "" ? "No match" : root.config.watch ? "Nothing copied yet" : "Clipboard history is off"
    }

    ListView {
        id: list

        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(contentHeight, root.listRoom)
        visible: root.results.length > 0
        clip: true
        spacing: Theme.rowGap
        boundsBehavior: Flickable.StopAtBounds
        currentIndex: root.selected

        // Entries keep their objects across refreshes while unchanged, so
        // their rows (and thumbnails) stay
        model: ScriptModel {
            values: root.results
            comparisonMode: ObjectComparison.Identity
        }

        ScrollFade {
            flick: list
        }

        delegate: Item {
            id: cell

            required property var modelData
            required property int index

            readonly property bool pinned: modelData.db === "pinned"
            readonly property string kind: Clipboard.kindOf(modelData)
            readonly property bool selected: index === root.selected
            // Only the selected row opens; a placeholder has nothing to show
            readonly property bool expanded: selected && kind !== "large"
            // An open image row: the picture, its text as the caption
            readonly property bool picture: expanded && kind === "image"
            // A label over the first pinned row, and over the first history
            // row when pinned ones are above it; none while searching
            readonly property string section: root.query !== "" ? "" : index === 0 ? (pinned ? "Pinned" : "") : root.results[index - 1]?.db !== modelData.db ? "History" : ""
            readonly property string thumbnail: Clipboard.thumbnails[modelData.key] ?? ""
            readonly property string thumbnailUrl: thumbnail !== "" ? "file://" + thumbnail : ""
            readonly property var lit: root.query !== "" ? Clipboard.ranges(modelData, root.query) : []
            readonly property string glyph: kind === "link" ? Icons.link : kind === "file" ? Icons.file : kind === "large" ? Icons.imageOff : kind === "image" && thumbnail === "" ? Icons.image : ""

            width: list.width
            implicitHeight: column.implicitHeight

            Component.onCompleted: if (modelData.kind === "image")
                Clipboard.requestThumbnail(modelData)

            ColumnLayout {
                id: column

                width: parent.width
                spacing: 0

                Section {
                    visible: cell.section !== ""
                    first: cell.index === 0
                    title: cell.section
                }

                ItemRow {
                    leadSlot: true
                    actionsOnSelect: false
                    selected: cell.selected
                    expanded: cell.expanded
                    title: cell.picture ? "" : cell.modelData.text
                    titleMatches: cell.picture ? [] : cell.lit
                    subtitle: cell.picture ? cell.modelData.text : ""
                    subtitleMatches: cell.picture ? cell.lit : []
                    // A path keeps its start and its file name
                    titleElide: cell.kind === "file" ? Text.ElideMiddle : Text.ElideRight
                    // An image too large to keep: no data, only what it was
                    muted: cell.kind === "large"
                    detail: cell.kind === "large" ? [cell.modelData.fmt, cell.modelData.size].filter(x => x !== "").join(" · ") : ""
                    media: cell.kind === "image" ? preview : null
                    onClicked: root.pick(cell.modelData, root.paste)

                    lead: [
                        Icon {
                            anchors.centerIn: parent
                            visible: cell.glyph !== "" && !cell.picture
                            width: Theme.iconMedium
                            height: Theme.iconMedium
                            path: cell.glyph !== "" ? cell.glyph : Icons.image
                            color: Theme.inkMuted
                        },
                        Swatch {
                            anchors.centerIn: parent
                            visible: cell.kind === "colour"
                            color: cell.modelData.swatch !== "" ? cell.modelData.swatch : "transparent"
                        },
                        Picture {
                            anchors.centerIn: parent
                            visible: cell.kind === "image" && cell.thumbnail !== "" && !cell.picture
                            width: Theme.thumbWidth
                            height: Theme.thumbHeight
                            radius: Theme.thumbRadius
                            source: visible ? cell.thumbnailUrl : ""
                        }
                    ]

                    actions: [
                        Button {
                            icon: cell.pinned ? "" : Icons.pin
                            text: cell.pinned ? "Unpin" : "Pin"
                            onClicked: root.togglePin(cell.modelData)
                        },
                        IconButton {
                            icon: Icons.x
                            name: "Remove"
                            onClicked: Clipboard.remove(cell.modelData)
                        }
                    ]
                }
            }

            // The open image row's picture: as high as Theme.previewHeight,
            // as wide as the image's shape asks
            Component {
                id: preview

                Picture {
                    implicitWidth: Math.round(Theme.previewHeight * cell.modelData.w / Math.max(1, cell.modelData.h))
                    implicitHeight: Theme.previewHeight
                    radius: Theme.previewRadius
                    source: cell.thumbnailUrl
                }
            }
        }
    }
}
