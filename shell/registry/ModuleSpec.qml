import QtQuick

// A module's manifest: shell/modules/<name>/Module.qml is one ModuleSpec. It
// declares what the module brings (its settings, panels, bar parts, peek kinds
// and the tools it runs); the framework derives the rest. nix/modules/gen.py
// lists every manifest in generated/Modules.qml and keeps them light: a
// Module.qml imports only QtQuick, Quickshell and qs.registry, so the settings
// check can load the manifests without the module's services. Every URL is a
// Qt.resolvedUrl() next to the manifest. Its runtime Scope is no declaration
// but a file beside the manifest, Main.qml (IPC handlers, Connections, its own
// windows), which the shell creates while the module is on
// (generated/Mains.qml).
QtObject {
    // The module's id: its folder's name ([a-z][a-z0-9_]*), checked by gen.py
    required property string name
    // The key that turns it on (Settings derives it unless the module declares
    // it; none when its prefixes leave out its name)
    readonly property string enableKey: name + ".enable"
    // The first words of the settings keys it owns (e.g. ["display", "brightness"]);
    // no two modules share one
    property list<string> prefixes: [name]
    // Other modules it imports (`import qs.modules.<other>`); gen.py refuses
    // any other module import. None is the goal.
    property list<string> needs: []
    // Entries of the dependency table (packaging/deps.json, by id) its
    // features run or load
    property list<string> deps: []
    // Its settings keys, each with its default, rule and docs
    property list<Key> settings
    // Its panels (island views)
    property list<PanelSpec> panels
    // Its parts of the bar
    property list<BarPartSpec> barParts
    // Its peek kinds
    property list<PeekSpec> peeks
}
