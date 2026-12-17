pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower

import qs.controls
import qs.island
import qs.lib
import qs.patterns
import qs.services
import qs.theme
import qs.widgets

// Power: the battery line (a battery present: its level, red below
// battery.low on battery, and UPower's time left or until full), the profile
// switcher (when power-profiles-daemon runs), the actions power.actions
// names as tiles, in its order. Awake (Idle.keepAwake) is a toggle, lit
// while on, and keeps the panel open; any other tile closes the island and
// runs. Those that can't be undone (Actions.js `asks`) ask first, as
// power.confirm says: "hold" runs once the pointer or Enter held the tile
// for Theme.holdTime (a ring fills, the label says Hold; letting go or
// leaving the tile cancels), "twice" arms it for Theme.confirmTimeout (the
// label says Again in bad) and a second click or Enter runs, "off" runs on
// the first click. A held key's repeats count for nothing. A second hold
// (the pointer and Enter at once) ends both; an arrow key, the key help and
// a change of power.confirm or power.actions end a hold and an Again.
//
// Keys: Left and Right move the keyboard focus between the tiles (from
// none, the first; they stop at the ends), Up to the profile switcher
// (whose own Left and Right pick), Down back to the tile it came from;
// Enter uses the focused tile; L locks at once; 1 2 3 pick the shown
// profiles by place. Nothing is focused on opening. F1 or "?" shows the
// keys (KeyHelp, from `keyList`); any key closes it. Esc and the rest go on
// to the island. Closing ends a hold and an Again.
PanelView {
    id: root

    readonly property var profiles: [
        {
            value: PowerProfile.PowerSaver,
            label: "Saver",
            icon: Icons.leaf
        },
        {
            value: PowerProfile.Balanced,
            label: "Balanced",
            icon: Icons.scale
        },
        {
            value: PowerProfile.Performance,
            label: "Performance",
            icon: Icons.gauge
        }
    ].filter(p => p.value !== PowerProfile.Performance || Power.hasPerformance)
    readonly property var icons: ({
            awake: Icons.coffee,
            lock: Icons.lock,
            sleep: Icons.moon,
            restart: Icons.rotateCcw,
            shutdown: Icons.power,
            logout: Icons.logOut
        })
    // After the level: "about 3 h 10 min left", "charging · full in about
    // 40 min"; without UPower's estimate nothing on battery, "on AC" plugged in
    readonly property string batteryDetail: Battery.charging ? (Battery.timeToFull > 0 ? "charging · full in about " + Format.duration(Battery.timeToFull) : "on AC") : Battery.timeToEmpty > 0 ? "about " + Format.duration(Battery.timeToEmpty) + " left" : ""

    // power.confirm: "hold", "twice" or "off"
    readonly property string confirm: Settings.valueAt("power.confirm")
    // The tile a hold runs ("" for none), what holds it ("pointer" or
    // "key") and how far the hold is, 0 to 1 (holdAnimation)
    property string holdId: ""
    property string holdBy: ""
    property real holdProgress: 0
    // The tile a first click armed ("twice"; "" for none)
    property string armedId: ""
    // The tile Down goes back to from the profile switcher
    property int lastTile: 0
    // The key help shows in place of the panel
    property alias helpOpen: help.open

    // The keys and what they do; the key help lists them. Read with press()
    // and release() below, which it describes.
    readonly property var keyList: {
        const tiles = Power.actions.length > 0;
        const asking = Power.actions.filter(a => a.asks).map(a => a.label).join(", ");
        const rows = [];
        if (tiles)
            rows.push({
                keys: "← →",
                text: "Move between the actions"
            });
        if (tiles && Power.profilesAvailable)
            rows.push({
                keys: "↑ ↓",
                text: "To the profiles and back"
            });
        if (tiles)
            rows.push({
                keys: "Enter",
                text: asking === "" || confirm === "off" ? "Run it" : (confirm === "hold" ? "Run it; held for " : "Run it; twice for ") + asking
            });
        rows.push({
            keys: "L",
            text: "Lock at once"
        });
        if (Power.profilesAvailable)
            rows.push({
                keys: profiles.map((p, i) => String(i + 1)).join(" "),
                text: "Pick a profile"
            });
        return rows.concat([
            {
                keys: "Esc",
                text: "Close"
            },
            {
                keys: "F1 · ?",
                text: "These keys"
            }
        ]);
    }

    // Whatever changes under a hold or an Again ends it: tiles made anew
    // may never report their release
    onConfirmChanged: reset()
    Connections {
        target: Power

        function onActionsChanged(): void {
            root.reset();
        }
    }

    onActiveChanged: {
        reset();
        if (active)
            opened();
    }
    // Made while already active (the gallery remakes its views)
    Component.onCompleted: {
        if (active)
            opened();
    }

    // Opening: the key help closed, nothing focused, the keys here
    function opened(): void {
        help.open = false;
        lastTile = 0;
        dropFocus();
    }

    // No tile or switcher focused; the keys stay with the view
    function dropFocus(): void {
        for (const t of tileItems())
            t.focus = false;
        switcher.focus = false;
        keys.forceActiveFocus();
    }

    // No hold, nothing armed
    function reset(): void {
        cancelHold();
        disarm();
    }

    // The tiles, in their order
    function tileItems(): var {
        const out = [];
        for (let i = 0; i < tileRepeater.count; i++)
            out.push(tileRepeater.itemAt(i));
        return out.filter(t => t !== null);
    }

    // Left and Right: the tile `delta` on from the focused one (from none,
    // the first)
    function moveFocus(delta: int): void {
        const list = tileItems();
        if (list.length === 0)
            return;
        lastTile = RowFocus.next(RowFocus.focused(list), delta, list.length);
        list[lastTile].forceActiveFocus();
    }

    // `action` runs only after a hold (power.confirm "hold")
    function holds(action: var): bool {
        return action.asks && confirm === "hold";
    }

    // A hold of tile `id` by `by` ("pointer" or "key"); a second one while
    // a hold runs ends both
    function startHold(id: string, by: string): void {
        if (holdId !== "") {
            cancelHold();
            return;
        }
        disarm();
        holdId = id;
        holdBy = by;
        holdAnimation.restart();
    }

    function cancelHold(): void {
        holdAnimation.stop();
        holdId = "";
        holdBy = "";
        holdProgress = 0;
    }

    function arm(id: string): void {
        armedId = id;
        disarmTimer.restart();
    }

    function disarm(): void {
        disarmTimer.stop();
        armedId = "";
    }

    // A tile used (a click, or Enter where no hold runs it): Awake toggles,
    // one that asks arms ("twice") or waits for its hold, the rest run
    function use(action: var): void {
        if (holds(action))
            return;
        if (action.asks && confirm === "twice" && armedId !== action.id) {
            arm(action.id);
            return;
        }
        disarm();
        if (action.id === "awake")
            Idle.keepAwake = !Idle.keepAwake;
        else
            run(action.id);
    }

    // Close first: the focus goes back to where it was taken from before
    // the lock (niri refuses focus moves while locked)
    function run(id: string): void {
        reset();
        IslandState.close();
        Power.run(id);
    }

    // The view's keys (keyList); the rest goes on to the island. With the
    // key help open any key only closes it.
    function press(event: var): bool {
        const helpWasOpen = help.open;
        if (help.keys(event, true) || helpWasOpen) {
            if (help.open) {
                reset();
                dropFocus();
            }
            return true;
        }
        if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))
            return false;
        const list = tileItems();
        // An arrow ends a hold or an Again
        const arrow = [Qt.Key_Left, Qt.Key_Right, Qt.Key_Up, Qt.Key_Down].includes(event.key);
        if (arrow)
            reset();
        switch (event.key) {
        case Qt.Key_Left:
        case Qt.Key_Right:
            moveFocus(event.key === Qt.Key_Left ? -1 : 1);
            return true;
        case Qt.Key_Up:
            if (switcher.visible)
                switcher.forceActiveFocus();
            return true;
        case Qt.Key_Down:
            if (RowFocus.focused(list) < 0 && list.length > 0) {
                lastTile = Math.min(lastTile, list.length - 1);
                list[lastTile].forceActiveFocus();
            }
            return true;
        case Qt.Key_Return:
        case Qt.Key_Enter:
            {
                // A held key's repeats do nothing
                const t = list[RowFocus.focused(list)];
                if (event.isAutoRepeat || t === undefined)
                    return true;
                t.keyUsed();
                if (holds(t.modelData))
                    startHold(t.modelData.id, "key");
                else
                    use(t.modelData);
                return true;
            }
        case Qt.Key_L:
            if (!event.isAutoRepeat)
                run("lock");
            return true;
        case Qt.Key_1:
        case Qt.Key_2:
        case Qt.Key_3:
            {
                if (!Power.profilesAvailable)
                    return false;
                const p = profiles[event.key - Qt.Key_1];
                if (p !== undefined)
                    Power.setProfile(p.value);
                return true;
            }
        }
        return false;
    }

    // Enter let go ends its hold; a held key's repeats don't
    function release(event: var): bool {
        if (event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter || event.isAutoRepeat || holdBy !== "key")
            return false;
        cancelHold();
        return true;
    }

    // The hold: its time is a safety catch, the same with every
    // island.motion and island.speed
    NumberAnimation {
        id: holdAnimation

        target: root
        property: "holdProgress"
        from: 0
        to: 1
        duration: Theme.holdTime
        onFinished: {
            if (root.holdId !== "")
                root.run(root.holdId);
        }
    }

    Timer {
        id: disarmTimer

        interval: Theme.confirmTimeout
        onTriggered: root.armedId = ""
    }

    // Holds the keys while no tile or the switcher has them
    FocusScope {
        id: keys

        Layout.fillWidth: true
        implicitHeight: content.implicitHeight
        Keys.onPressed: event => {
            event.accepted = root.press(event);
        }
        Keys.onReleased: event => {
            event.accepted = root.release(event);
        }

        ColumnLayout {
            id: content

            width: parent.width
            spacing: Theme.panelGap

            // The battery line over the profiles
            ColumnLayout {
                Layout.fillWidth: true
                visible: (Battery.present || Power.profilesAvailable) && !root.helpOpen
                spacing: Theme.gap

                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Theme.batteryLineHeight
                    Layout.leftMargin: Theme.batteryLineInset
                    Layout.rightMargin: Theme.batteryLineInset
                    visible: Battery.present
                    spacing: Theme.rowPadding

                    Icon {
                        implicitWidth: Theme.iconMedium
                        implicitHeight: Theme.iconMedium
                        path: Battery.charging ? Icons.batteryCharging : Icons.battery
                        color: Battery.charging ? Theme.good : Theme.inkDim
                    }

                    Label {
                        text: Format.percent(Battery.batteryLevel)
                        color: Battery.batteryLow ? Theme.bad : Theme.ink
                        tabular: true
                    }

                    Label {
                        Layout.fillWidth: true
                        text: root.batteryDetail
                        color: Theme.inkDim
                        font.pixelSize: Theme.smallFontSize
                    }
                }

                // Stays open: the raised segment shows the switch took
                Segmented {
                    id: switcher

                    Layout.fillWidth: true
                    Layout.leftMargin: Theme.gapTight
                    Layout.rightMargin: Theme.gapTight
                    visible: Power.profilesAvailable
                    stretch: true
                    model: root.profiles
                    current: root.profiles.findIndex(p => p.value === Power.profile)
                    onPicked: index => Power.setProfile(root.profiles[index].value)
                }
            }

            // The tiles power.actions names; none, no row
            RowLayout {
                Layout.fillWidth: true
                visible: Power.actions.length > 0 && !root.helpOpen
                spacing: Theme.gap

                Repeater {
                    id: tileRepeater

                    model: Power.actions

                    Tile {
                        id: tile

                        required property var modelData
                        readonly property bool awake: modelData.id === "awake"

                        holding: root.holdId === modelData.id
                        progress: holding ? root.holdProgress : 0
                        armed: root.armedId === modelData.id
                        text: holding ? "Hold" : armed ? "Again" : modelData.label
                        icon: root.icons[modelData.id] ?? Icons.power
                        checkable: awake
                        lit: awake && Idle.keepAwake
                        onClicked: root.use(tile.modelData)
                        // The pointer holds it ("hold"): letting go or
                        // leaving the tile before the hold ran cancels it
                        onPressedChanged: {
                            if (tile.pressed && root.holds(tile.modelData))
                                root.startHold(tile.modelData.id, "pointer");
                            else if (!tile.pressed && root.holdBy === "pointer" && root.holdId === tile.modelData.id)
                                root.cancelHold();
                        }

                        CaptionSource {
                            hovered: tile.awake && tile.hovered
                            icon: Icons.coffee
                            name: "Keep awake"
                            detail: Idle.keepAwake ? "on" : "off"
                        }
                    }
                }
            }

            KeyHelp {
                id: help

                rows: root.keyList
            }
        }
    }
}
