pragma ComponentBehavior: Bound

import QtQuick

// One zone of the bar: its parts in a row, in the order of the settings, as
// tall as the bar. `budget`: the widest its parts may get before the bar
// would pass barMaxWidth, read only by the zone holding the part that folds
// (foldAt, its index there; -1 elsewhere).
Item {
    id: zone

    // The part names it holds (bar.left, bar.center or bar.right)
    required property var names
    // The parts by their names: a Component of a BarPart each, null for a
    // module's part while its module is off (BarView)
    required property var parts
    property real spacing: 0
    property real budget: 0
    property int foldAt: -1

    // The wheel over a zone holding the workspace dots (BarView steps to the
    // previous or next workspace)
    signal scrolled(event: WheelEvent)

    // The slots in order, kept as the Repeater adds and removes them
    // (bindings reading itemAt() miss slots that come later)
    property var slotList: []

    // The room the part that folds has: the budget less the other shown
    // parts, the spacings and its own divider. Never reads its own slot's
    // width or the zone's (a binding loop).
    readonly property real foldRoom: {
        if (foldAt < 0)
            return 0;
        let others = 0;
        let n = 1;
        for (let i = 0; i < slotList.length; i++) {
            const slot = slotList[i] as Slot;
            if (!slot || i === foldAt)
                continue;
            if (slot.shown) {
                n++;
                others += slot.implicitWidth;
            }
        }
        const own = slotList[foldAt] as Slot;
        const divider = own && own.divided ? 1 + spacing : 0;
        return budget - others - spacing * (n - 1) - divider;
    }
    // How many items the part that folds draws (0 without one here)
    readonly property int foldCount: {
        const own = foldAt < 0 ? null : slotList[foldAt] as Slot;
        return own && own.part ? own.part.count : 0;
    }

    // A divider goes before the shown slot at `index` when the shown
    // slot before it is a status part and it isn't, or the other way
    function dividedAt(index: int): bool {
        const here = slotList[index] as Slot;
        for (let i = index - 1; here && i >= 0; i--) {
            const before = slotList[i] as Slot;
            if (before && before.shown)
                return before.status !== here.status;
        }
        return false;
    }

    anchors.top: parent.top
    anchors.bottom: parent.bottom
    implicitWidth: row.implicitWidth

    Row {
        id: row

        anchors.verticalCenter: parent.verticalCenter
        spacing: zone.spacing

        Repeater {
            id: slots

            model: zone.names
            onItemAdded: (index, item) => {
                const all = zone.slotList.slice();
                all.splice(index, 0, item);
                zone.slotList = all;
            }
            onItemRemoved: (index, item) => zone.slotList = zone.slotList.filter(s => s !== item)

            Slot {
                owner: zone
            }
        }
    }

    // Anywhere over the zone holding the dots: the previous or next
    // workspace. The vertical wheel only.
    WheelHandler {
        target: null
        enabled: zone.names.includes("workspaces")
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => zone.scrolled(event)
    }
}
