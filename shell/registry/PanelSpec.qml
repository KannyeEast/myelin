import QtQuick

// A panel a module brings: one island view, its dock icon and its place in the
// dock. It is on while its module is (`<module>.enable`).
QtObject {
    // Its id for `island open`, dock.sections and dock.items: a string
    // literal, no core view's and no other panel's (gen.py checks)
    required property string name
    // The name the user sees
    property string title
    // The name of the Icons property its dock icon shows
    property string icon
    // Its section in the default dock (one of Views.groups), or "" for none
    property string group
    // Its place within that section, lowest first
    property int order
    // The view (extends PanelView), as Qt.resolvedUrl("<Name>.qml") of a file
    // beside the manifest: gen.py reads it from the manifest's text and
    // writes the view into generated/Panels.qml, a typed instance that
    // exists while the module is on
    property url view
}
