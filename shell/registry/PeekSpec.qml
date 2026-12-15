import QtQuick

// A kind of peek (the compact view of one event; PeekKinds lists them). A
// level or status peek is drawn from what `present` makes of its event's
// data; a wide peek loads `content`.
QtObject {
    // Its name (Peeks.level(kind, ...), Peeks.status(kind, ...))
    required property string kind
    // "level" (a level bar), "status" (a glyph and a line) or "wide"
    property string shape
    // Which peek wins when two wait: "level", "prompt" (a request that
    // waits for an answer), "critical", "status", "normal" or "low" (Peeks
    // holds their order)
    property string rank
    // The panel a click on it opens, or "" for none
    property string opens
    // Which peek.fullscreen class it follows over a fullscreen window:
    // "level", "critical", "normal", "low", "status" or "always"; empty
    // for a kind whose source decides (the notifications module's)
    property string fullscreen
    // A level or status peek's look from its event's data: data => ({ icon,
    // value, muted, text }). `icon` names an icon of theme/Icons.qml; a
    // level peek reads `value` (the level, 0 to 1) and `muted` (a grey
    // fill, "Muted"), a status peek `text` (in place of the level bar) and
    // `value` (the text after it).
    property var present
    // A wide peek's content (extends PeekContent); empty for the others
    property url content
}
