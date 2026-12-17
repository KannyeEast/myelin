import QtQuick

// A part of the bar: the core's (BarParts.qml lists them) and those a module
// brings. The defaults of bar.left, bar.center and bar.right and the names
// those keys take come from these.
QtObject {
    // Its name in bar.left, bar.center and bar.right
    required property string name
    // Its zone by default: "left", "center", "right", or "backdrop" (drawn
    // behind the zones; one part at most)
    property string zone
    // Its place within that zone, lowest first
    property int order
    // A status part: a divider sets it apart from the others
    property bool status
    // It folds into a `+n` chip when the bar has no room for it
    property bool folds
    // A module's part: Qt.resolvedUrl("<Name>.qml") of a file beside its
    // manifest that extends island/bar/BarPart (nix/modules/gen.py checks it,
    // generated/PartViews.qml holds it); the core's leave it empty: BarView
    // draws them
    property url part
}
