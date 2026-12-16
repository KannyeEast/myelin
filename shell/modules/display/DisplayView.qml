pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.controls
import qs.island
import qs.lib
import qs.patterns
import qs.services
import qs.theme

import "Outputs.js" as Outputs

// Display: the brightness of the display on the island's output first (the
// primary row, without a name unless there is more than one display), then
// every other display under "Other displays", named, in the order of the
// outputs, and the keyboard light under "Keyboard": with at most
// display.keyboardSteps levels above off as steps (keyboardSteps names
// them), else a slider; with no display it is the primary row, without the
// label. Nothing to adjust: an empty state, and no dock icon.
//
// The Linked chip on "Other displays" (Brightness.linked): the primary row
// leads, every other display follows it keeping its offset; moving another
// row alone turns it off. A DDC monitor's value reads "…" until it took
// the change (Brightness writes it once the slider stops). A display
// plugged in or out fades its row in or out, the rows after it move.
//
// Keys: Up and Down move the keyboard focus between the rows (and the
// chip), from the first; Left and Right step the focused row by
// display.step, with none focused the first one.
PanelView {
    id: root

    readonly property var displays: Brightness.displays
    readonly property var keyboardLight: Brightness.keyboard
    readonly property bool adjustable: displays.length > 0 || keyboardLight !== null
    // The display on the island's output, else the first
    readonly property var primary: Outputs.onOutputOrFirst(displays, IslandState.output)
    readonly property bool primaryHere: primary !== null && Outputs.onOutput(primary, IslandState.output)
    // The rest, in the order of the outputs; displays on no known output
    // after them, in Brightness' order
    readonly property var others: {
        const names = root.outputNames(Quickshell.screens);
        const rank = d => {
            const i = names.indexOf(d.output);
            return i < 0 ? names.length : i;
        };
        return displays.filter(d => d !== root.primary).sort((a, b) => rank(a) - rank(b));
    }
    // Other displays shown: there are some, or the last one's row still
    // fades out
    readonly property bool othersShown: others.length > 0 || othersList.rows > 0
    // The keyboard light's steps' names, from Off up (one per raw level),
    // while its max is at most display.keyboardSteps; else none: a slider
    readonly property var keyboardSteps: {
        const max = keyboardLight?.max ?? 0;
        if (max < 1 || max > Settings.display.keyboardSteps)
            return [];
        const named = [["On"], ["Low", "High"], ["Low", "Medium", "High"]];
        return ["Off"].concat(named[max - 1] ?? Array.from({
            length: max
        }, (_, i) => String(i + 1)));
    }
    // A slider's step for the wheel and the keys
    readonly property real step: Settings.display.step / 100

    docked: adjustable

    // Opened: the keys come here, no row focused yet
    onActiveChanged: {
        for (const c of stops())
            c.focus = false;
        if (active)
            keys.forceActiveFocus();
    }

    // What the keys move between, top to bottom: the rows' controls and the
    // chip
    function stops(): var {
        const list = [primaryRow.control, linkChip];
        for (let i = 0; i < othersList.count; i++)
            list.push(othersList.itemAtIndex(i)?.control ?? null);
        list.push(keyboardRow.control);
        return list.filter(c => c !== null && c.visible);
    }

    // Up and Down: the focus `delta` stops on (to the first when none has it)
    function moveFocus(delta: int): void {
        const list = stops();
        if (list.length === 0)
            return;
        list[RowFocus.next(RowFocus.focused(list), delta, list.length)].forceActiveFocus();
    }

    // Left and Right that no focused control took: with none focused, the
    // first row takes the focus and the step
    function stepFirst(dir: int): void {
        const list = stops();
        if (list.length === 0 || RowFocus.focused(list) >= 0)
            return;
        list[0].forceActiveFocus();
        list[0].stepBy(dir);
    }

    // A display's value: "…" while a monitor hasn't taken it yet
    function valueOf(level: real, waiting: bool): string {
        return waiting ? "…" : Format.percent(level);
    }

    // DDC monitors are read again when the view opens (they aren't polled)
    Binding {
        target: Brightness
        property: "viewing"
        value: root.active
    }

    // Takes var: Quickshell.screens is a typed list
    function outputNames(screens: var): var {
        return Array.from(screens).map(s => s.name);
    }

    // A display's name: its label and, when known and other, its output
    function nameOf(d: var): string {
        return Outputs.nameOf(d, " · ", "");
    }

    // Holds the keys while no control has them (a focused row that went
    // away leaves them here)
    FocusScope {
        id: keys

        Layout.fillWidth: true
        implicitHeight: content.implicitHeight
        Keys.onUpPressed: root.moveFocus(-1)
        Keys.onDownPressed: root.moveFocus(1)
        Keys.onLeftPressed: root.stepFirst(-1)
        Keys.onRightPressed: root.stepFirst(1)

        ColumnLayout {
            id: content

            width: parent.width
            spacing: Theme.panelGap

            LevelRow {
                id: primaryRow

                visible: root.primary !== null
                titleInline: true
                icon: Icons.sun
                step: root.step
                // Named when there is more than one display, or when it is on
                // another output than the island's
                subtitle: root.primary === null || root.displays.length === 1 && root.primaryHere ? "" : root.primaryHere ? root.primary.label + " · this screen" : root.nameOf(root.primary)
                value: root.primary?.level ?? 0
                valueText: root.valueOf(value, root.primary?.waiting ?? false)
                onMoved: value => Brightness.lead(root.primary, value)
            }

            ColumnLayout {
                Layout.fillWidth: true
                visible: root.othersShown || root.keyboardLight !== null
                spacing: Theme.rowGap

                Section {
                    visible: root.othersShown
                    first: true
                    title: "Other displays"
                    trailing: Chip {
                        id: linkChip

                        icon: Icons.link
                        text: "Linked"
                        active: Brightness.linked
                        onClicked: Brightness.linked = !Brightness.linked
                    }
                }

                ListView {
                    id: othersList

                    // Its rows (delegates), one still fading out included
                    property int rows: 0

                    Layout.fillWidth: true
                    // As tall as its rows, a fading one too (contentHeight
                    // drops at once)
                    Layout.preferredHeight: Math.max(contentHeight, contentItem.childrenRect.height)
                    visible: count > 0 || rows > 0
                    interactive: false
                    spacing: Theme.rowGap
                    model: ScriptModel {
                        values: root.others
                    }

                    add: Transition {
                        NumberAnimation {
                            property: "opacity"
                            from: 0
                            to: 1
                            duration: Theme.quickDuration
                        }
                    }
                    remove: Transition {
                        NumberAnimation {
                            property: "opacity"
                            to: 0
                            duration: Theme.quickDuration
                        }
                    }
                    displaced: Transition {
                        NumberAnimation {
                            property: "y"
                            duration: Theme.rowMove
                            easing.type: Theme.morphEasing
                        }
                    }

                    delegate: Item {
                        id: other

                        required property var modelData
                        readonly property Item control: otherRow.control
                        // What the row shows; a display that went away keeps it
                        // while its row fades out
                        property var shown: ({
                                name: "",
                                level: 0,
                                waiting: false
                            })

                        width: othersList.width
                        Component.onCompleted: othersList.rows++
                        // (the view itself may go first, with the module)
                        Component.onDestruction: if (othersList)
                            othersList.rows--
                        implicitHeight: otherBox.implicitHeight

                        Binding {
                            target: other
                            property: "shown"
                            when: !!other.modelData
                            value: other.modelData ? {
                                name: root.nameOf(other.modelData),
                                level: other.modelData.level,
                                waiting: other.modelData.waiting
                            } : null
                            restoreMode: Binding.RestoreNone
                        }

                        ColumnLayout {
                            id: otherBox

                            width: parent.width
                            spacing: 0

                            LevelRow {
                                id: otherRow

                                titleInline: true
                                icon: Icons.sun
                                step: root.step
                                title: other.shown.name
                                value: other.shown.level
                                valueText: root.valueOf(value, other.shown.waiting)
                                // Alone: Linked goes off
                                onMoved: value => {
                                    Brightness.linked = false;
                                    Brightness.setLevel(other.modelData, value);
                                }
                            }
                        }
                    }
                }

                Section {
                    visible: root.keyboardLight !== null && root.primary !== null
                    first: !root.othersShown
                    title: "Keyboard"
                }

                LevelRow {
                    id: keyboardRow

                    visible: root.keyboardLight !== null
                    titleInline: true
                    icon: Icons.keyboard
                    step: root.step
                    title: "Keyboard light"
                    steps: root.keyboardSteps
                    value: root.keyboardLight?.level ?? 0
                    onMoved: value => Brightness.setLevel(root.keyboardLight, value)
                }
            }

            EmptyState {
                visible: !root.adjustable
                text: "No adjustable displays"
                reason: "Needs a backlight or a DDC/CI monitor"
            }
        }
    }
}
