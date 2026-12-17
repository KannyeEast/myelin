pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.controls
import qs.patterns
import qs.services
import qs.theme
import qs.widgets
import "../../services/Match.js" as Match

// One row of the settings page (SettingsView, as its list's delegate;
// `view` is the page). A group: its icon, title, "n changed" in the accent
// while some of its rows are, the count of its rows and a chevron; a click
// opens it. A key: its label ("Group · Label" in a search over every group),
// its key path in mono under it (or the warn line: a refused change, or a
// value a file got wrong), Reset while overrides.json changes it, and its
// control, or its value as text (read-only, or a key only the files set)
// with the copy button while it is under the pointer or selected.
ItemRow {
    id: row

    required property var modelData
    required property int index
    // The SettingsView
    required property var view

    readonly property bool isGroup: modelData.kind === "group"
    readonly property string key: isGroup ? "" : modelData.key
    readonly property bool fileOnly: !isGroup && Settings.schema.fileOnly.includes(key)
    // The value as text, no control
    readonly property bool asText: !isGroup && (view.readOnly || fileOnly)
    readonly property var value: isGroup || modelData.kind === "palette" ? undefined : Settings.valueAt(key)
    readonly property var rule: isGroup ? ({}) : Settings.rules[modelData.keys[0]] ?? {}
    readonly property var issue: isGroup ? undefined : Settings.issues[key]
    readonly property string refusal: !isGroup && view.refused?.key === key ? view.refused.text : ""
    readonly property bool changedRow: !isGroup && view.changed(modelData)
    readonly property int changedCount: isGroup ? modelData.rows.filter(r => view.changed(r)).length : 0
    readonly property string titleText: isGroup ? modelData.title : view.groupId === "" ? `${modelData.group} · ${modelData.label}` : modelData.label
    // The reset button's name: where the value goes back to
    readonly property string backTo: isGroup ? "" : Settings.holdsIn(Settings.file, key) ? "settings.json's value" : Settings.systemOf(key) !== "" ? "the system settings' value" : "the default"

    // The text row's editor (fieldView), else null
    readonly property var editor: modelData.kind === "text" && !asText ? control.item : null

    // A text row's field takes the keyboard (Enter on the row)
    function edit(): void {
        if (editor)
            editor.edit();
    }

    // A text row's field sets its text, as Enter does
    function accept(): void {
        if (editor)
            editor.accept();
    }

    title: titleText
    titleMatches: view.words.length > 0 ? Match.wordRanges(Match.foldMap(titleText), view.words) : []
    subtitle: isGroup ? "" : refusal !== "" ? refusal : issue ? view.issueText(key, issue) : key
    subtitleMono: !isGroup && refusal === "" && !issue
    subtitleColor: refusal !== "" || issue ? Theme.warn : Theme.inkMuted
    subtitleMatches: subtitleMono && view.words.length > 0 ? Match.wordRanges(Match.foldMap(key), view.words) : []
    mark: changedRow
    onClicked: if (isGroup)
        view.openGroup(modelData.id)

    // A group's icon; a key's row has none (no width)
    lead: Item {
        implicitWidth: row.isGroup ? Theme.rowIconSize : 0
        implicitHeight: Theme.rowIconSize

        Icon {
            anchors.centerIn: parent
            visible: row.isGroup
            width: Theme.iconMedium
            height: Theme.iconMedium
            path: row.isGroup ? Icons[row.modelData.icon] ?? "" : ""
            color: Theme.inkDim
        }
    }

    trailing: [
        Label {
            visible: row.changedCount > 0
            text: `${row.changedCount} changed`
            color: Theme.accentInk
            font.pixelSize: Theme.smallFontSize
        },
        Label {
            visible: row.isGroup
            text: row.isGroup ? String(row.modelData.rows.length) : ""
            color: Theme.inkMuted
            font.pixelSize: Theme.smallFontSize
        },
        Icon {
            visible: row.isGroup
            width: Theme.iconSmall
            height: Theme.iconSmall
            path: Icons.chevronRight
            color: Theme.inkMuted
        },
        IconButton {
            visible: row.changedRow && !Settings.overridesBroken
            icon: Icons.rotateCcw
            name: `Back to ${row.backTo}`
            onClicked: row.view.reset(row.modelData)
        },
        Loader {
            id: control

            active: !row.isGroup
            sourceComponent: row.asText ? asTextView : row.modelData.kind === "bool" ? switchView : row.modelData.kind === "enum" ? choiceView : row.modelData.kind === "number" ? stepperView : row.modelData.kind === "text" ? fieldView : summaryView
        },
        IconButton {
            visible: row.asText && (row.hovered || row.selected)
            icon: Icons.copy
            name: "Copy as JSON"
            onClicked: row.view.copy(row.modelData)
        }
    ]

    Component {
        id: asTextView

        // Elided past Theme.rowDetailShare of the row
        Item {
            implicitWidth: Math.min(valueLabel.implicitWidth, Math.round(row.width * Theme.rowDetailShare))
            implicitHeight: valueLabel.implicitHeight

            Label {
                id: valueLabel

                width: parent.width
                text: row.view.valueText(row.modelData)
                horizontalAlignment: Text.AlignRight
                elide: Text.ElideRight
            }
        }
    }

    Component {
        id: switchView

        Switch {
            checked: row.value === true
            name: row.modelData.label
            onToggled: row.view.change(row.key, !row.value)
        }
    }

    Component {
        id: choiceView

        Segmented {
            readonly property var choices: row.rule.oneOf ?? []

            model: choices.map(c => row.view.choiceText(c))
            current: choices.indexOf(row.value)
            onPicked: index => row.view.change(row.key, choices[index])
        }
    }

    Component {
        id: stepperView

        Stepper {
            value: row.value ?? 0
            min: row.rule.min ?? -Infinity
            max: row.rule.max ?? Infinity
            step: row.view.stepOf(row.key)
            unit: Settings.entries.find(e => e.key === row.key)?.unit ?? ""
            onMoved: value => row.view.change(row.key, value)
        }
    }

    // Enter or leaving it sets the text; Esc puts the value back. A colour
    // has its swatch before it.
    Component {
        id: fieldView

        RowLayout {
            id: editor

            readonly property string current: String(row.value ?? "")

            function edit(): void {
                field.selectAll();
            }

            function accept(): void {
                commit();
                row.view.focusSearch();
            }

            function commit(): void {
                if (field.text !== current)
                    row.view.change(row.key, field.text);
            }

            spacing: Theme.gap
            onCurrentChanged: if (!field.activeFocus)
                field.setText(current)

            Swatch {
                visible: row.rule.color === true
                color: Settings.isColor(editor.current) ? editor.current : "transparent"
            }

            Field {
                id: field

                Layout.fillWidth: false
                Layout.preferredWidth: Math.round(row.width * Theme.rowDetailShare)
                boxed: true
                Component.onCompleted: setText(editor.current)
                onAccepted: editor.accept()
                onCancelled: {
                    setText(editor.current);
                    row.view.refused = null;
                    row.view.focusSearch();
                }
                onActiveFocusChanged: if (!activeFocus)
                    editor.commit()
            }
        }
    }

    // A list or a map (and the palette): a summary and Open file, or Copy
    Component {
        id: summaryView

        RowLayout {
            spacing: Theme.gap

            Label {
                Layout.maximumWidth: Math.round(row.width * Theme.rowDetailShare)
                text: row.view.valueText(row.modelData)
                color: Theme.inkMuted
                font.pixelSize: Theme.smallFontSize
                elide: Text.ElideRight
            }

            Button {
                visible: row.view.canOpen
                text: "Open file"
                onClicked: row.view.openFile()
            }

            IconButton {
                visible: !row.view.canOpen
                icon: Icons.copy
                name: "Copy as JSON"
                onClicked: row.view.copy(row.modelData)
            }
        }
    }
}
