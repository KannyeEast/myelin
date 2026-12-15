import QtQuick
import QtQuick.Layouts

import qs.theme

// The content of a wide peek kind from the registry (PeekSpec.content). The
// frame (PeekView) draws the lead and the two lines from these properties;
// the content's children fill its right slot (only as wide as they are).
// Arming is the frame's: controls that take clicks wait until the peek has
// been fully in for `armDelay` with the same `armKey`, so a click meant for
// what was there before never lands on them.
RowLayout {
    // The peek's event data (PeekView.info: what IslandState.peekData was
    // while the peek showed, kept while it fades out); the frame sets it
    property var info: ({})
    // The pointer is on the peek; the frame sets it
    property bool hovered: false

    // The first line, in tabular digits with tabularTitle, in titleColor
    property string title
    property bool tabularTitle: false
    property color titleColor: Theme.ink
    // The second line; with richLine it is styled text (StyledText), in
    // tabular digits with tabular
    property string line
    property bool richLine: false
    property bool tabular: false
    // The lead (NotificationIcon): a picture, else a themed icon, else the
    // glyph its app's name picks
    property string leadImage
    property string leadIcon
    property string leadApp
    // It has something to show; false once its event is gone while the peek
    // fades out (no lead, no right slot)
    property bool present: true
    // Its right slot has something to show now; false leaves the slot out
    // (an empty one would still take a spacing in the frame's row)
    property bool slotShown: true
    // Its controls answer with a click: they, and a click on the peek, wait
    // until the frame has armed them
    property bool takesClicks: false
    // What the arming is for: a new key starts the wait again; "": nothing
    // to answer yet (with takesClicks its controls stay disabled)
    property string armKey
    // ms the peek must have been fully in with the same armKey
    property int armDelay: 0

    // A click on the peek (once armed): true when the content handled it;
    // false lets the frame open what its PeekSpec opens
    function clicked(): bool {
        return false;
    }

    // A right-click on the peek, before the frame ends it ("dismissed")
    function rightClicked(): void {
    }

    spacing: Theme.rowPadding
}
