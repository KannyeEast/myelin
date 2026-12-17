import QtQuick

import qs.registry
import qs.theme

// One part of a zone, after its divider when it has one. The zone's part
// that folds (its foldAt) gets the zone's room for it.
Row {
    id: slot

    required property string modelData
    required property int index
    // The zone it is in
    required property Zone owner

    // The part loaded (null for a name no part has or whose module is off)
    readonly property BarPart part: loader.item as BarPart
    readonly property bool shown: part !== null && part.shown
    readonly property bool status: BarParts.isStatus(modelData)
    readonly property bool divided: shown && owner.dividedAt(index)
    // Also checks the name: while the settings change, foldAt may point
    // at a slot that is about to go
    readonly property bool folds: owner.foldAt === index && modelData === BarParts.folding

    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    spacing: owner.spacing
    visible: shown

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        visible: slot.divided
        width: 1
        height: Theme.statusDividerHeight
        color: Theme.divider
    }

    Loader {
        id: loader

        anchors.verticalCenter: parent.verticalCenter
        sourceComponent: slot.owner.parts[slot.modelData]
    }

    // Only the part that folds gets `room`, never below 0 (-1 means it
    // doesn't fold): no target elsewhere
    Binding {
        target: slot.folds ? slot.part : null
        property: "room"
        value: Math.max(0, slot.owner.foldRoom)
    }
}
