import QtQuick

// One settings key: its default, the rule its values follow and its docs, in
// one place. A module's manifest lists its keys (ModuleSpec.settings); each
// sits under one of the module's prefixes or bar.<one of its bar parts>.
// The rule fields mean what they mean in Settings.coreRules; a default is a
// value or a list (a tree of keys is several Keys) and passes its own rule.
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
    // An array of names from a set Settings knows (Settings.sets: "views",
    // "coreViews", "barParts"); a name outside it is left out with a warning
    property string among
    // function(item) giving what is wrong with one array item, or ""
    property var each
    // function(array) giving what is wrong across its items, or ""
    property var whole
    // An old key: while set (away from its default) it wins over this key,
    // with a warning
    property string replacedBy
    // function(old value) giving the value written at replacedBy; none: the
    // old value as it is
    property var map
    // function(old value, values) giving the value an old key stands for
    // where it stands for only a part of replacedBy (one kind's share of a
    // shared key): nothing is written, its reader asks
    // Settings.resolved(key)
    property var resolve
    // The unit a number is in (the settings page's stepper shows it)
    property string unit
    // The settings page's name for it, and its one-line description
    property string label
    property string doc
    // Left off the settings page (still read from the files)
    property bool advanced
}
