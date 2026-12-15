pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.island
import qs.patterns
import qs.theme

// Display: the brightness of the display on the island's output first (the
// primary row, without a name unless there is more than one display), then
// every other display under "Other displays", named, in the order of the
// outputs, and the keyboard light under "Keyboard": with three levels or
// fewer as steps (Off / Low / High, Off / On), else a slider; with no
// display it is the primary row, without the label. Nothing to adjust: an
// empty state, and no dock icon. A drag is sent as fast as the display
// takes it (Brightness coalesces).
PanelView {
    id: root

    readonly property var displays: Brightness.displays
    readonly property var keyboardLight: Brightness.keyboard
    readonly property bool adjustable: displays.length > 0 || keyboardLight !== null
    // The display on the island's output, else the first
    readonly property var primary: displays.find(d => root.here(d)) ?? displays[0] ?? null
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
    // A keyboard light with three levels or fewer: its steps' names
    readonly property var keyboardSteps: keyboardLight === null || keyboardLight.max > 2 ? [] : keyboardLight.max === 1 ? ["Off", "On"] : ["Off", "Low", "High"]

    docked: adjustable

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

    function here(d: var): bool {
        return d.output !== "" && d.output === IslandState.output;
    }

    // A display's name: its label and, when known and other, its output
    function nameOf(d: var): string {
        return d.output !== "" && d.output !== d.label ? d.label + " · " + d.output : d.label;
    }

    LevelRow {
        visible: root.primary !== null
        titleInline: true
        icon: Icons.sun
        // Named when there is more than one display, or when it is on
        // another output than the island's
        subtitle: root.primary === null || root.displays.length === 1 && root.here(root.primary) ? "" : root.here(root.primary) ? root.primary.label + " · this screen" : root.nameOf(root.primary)
        value: root.primary?.level ?? 0
        onMoved: value => Brightness.setLevel(root.primary, value)
    }

    ColumnLayout {
        Layout.fillWidth: true
        visible: root.others.length > 0 || root.keyboardLight !== null
        spacing: Theme.rowGap

        Section {
            visible: root.others.length > 0
            first: true
            title: "Other displays"
        }

        Repeater {
            model: ScriptModel {
                values: root.others
            }

            LevelRow {
                id: other

                required property var modelData

                titleInline: true
                icon: Icons.sun
                title: root.nameOf(modelData)
                value: modelData.level
                onMoved: value => Brightness.setLevel(other.modelData, value)
            }
        }

        Section {
            visible: root.keyboardLight !== null && root.primary !== null
            first: root.others.length === 0
            title: "Keyboard"
        }

        LevelRow {
            visible: root.keyboardLight !== null
            titleInline: true
            icon: Icons.keyboard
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
