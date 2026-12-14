import QtQuick

// A kind of peek a module brings (the compact view of one event), or the
// core (PeekKinds.core). Level and status peeks are drawn from their data; a
// wide peek loads `content`.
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
    // "level", "critical", "normal", "low", "status" or "always"
    property string fullscreen
    // A wide peek's content (extends PeekContent); empty for the others
    property url content
}
