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
    // The first line
    property string title
    // The second line; with richLine it is styled text (StyledText), in
    // tabular digits with tabular
    property string line
    property bool richLine: false
    property bool tabular: false
    // The app whose glyph leads the row (NotificationIcon's `app`)
    property string leadApp
    // It has something to show; false once its event is gone while the peek
    // fades out (no lead, no right slot)
    property bool present: true
    // Its controls answer with a click: they, and a click on the peek, wait
    // until the frame has armed them
    property bool takesClicks: false
    // What the arming is for: a new key starts the wait again; "": nothing
    // to answer yet (with takesClicks its controls stay disabled)
    property string armKey
    // ms the peek must have been fully in with the same armKey
    property int armDelay: 0

    spacing: Theme.rowPadding
}
