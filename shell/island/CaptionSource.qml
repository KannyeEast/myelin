import QtQuick

// What one hoverable item puts in the caption slot (Caption): set `hovered`
// from the item's hover and the texts from its state. Shows while hovered,
// follows text changes at once, and gives the slot back when the item goes.
QtObject {
    id: root

    property bool hovered: false
    // An Icons path, an image URL, or "" for none
    property string icon: ""
    property string name: ""
    property string detail: ""

    function update(): void {
        if (hovered)
            Caption.show(root, icon, name, detail);
        else
            Caption.hide(root);
    }

    onHoveredChanged: update()
    onIconChanged: if (hovered)
        update()
    onNameChanged: if (hovered)
        update()
    onDetailChanged: if (hovered)
        update()

    Component.onDestruction: Caption.hide(root)
}
