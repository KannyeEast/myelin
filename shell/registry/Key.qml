import QtQuick

// One settings key: its default, the rule its values follow and its docs, in
// one place. A module's manifest lists its keys (ModuleSpec.settings). The
// rule fields mean what they mean in Settings.rules.
QtObject {
    // The key's path, e.g. "clipboard.max"
    required property string key
    // Its default (`default` is a QML keyword)
    property var value
    // The allowed strings
    property list<string> oneOf
    // The smallest and the largest number
    property var min
    property var max
    // Whole numbers only
    property bool integer
    // The kind of an array's items (else the kind of the default's first item)
    property string element
    // An array needs at least one item
    property bool nonEmpty
    // A colour Qt can read
    property bool color
    // A string format (a RegExp), and how to name it in a warning
    property var pattern
    property string hint
    // An array of names from a set the registry knows: "views",
    // "coreViews", "barParts" or "peekKinds"
    property string among
    // function(item) giving what is wrong with one array item, or ""
    property var each
    // function(array) giving what is wrong across its items, or ""
    property var whole
    // An old key: still read while set, as the value of this key
    property string replacedBy
    // function(old value) giving the value for replacedBy; none: as it is
    property var map
    // function(values) giving the value an old key stands for, where `map`
    // can't (it falls back per kind, or reads another default)
    property var resolve
    // The unit a number is in (the settings page's stepper shows it)
    property string unit
    // The settings page's name for it, and its one-line description
    property string label
    property string doc
    // Left off the settings page (still read from the files)
    property bool advanced
}
