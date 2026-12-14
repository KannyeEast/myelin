// A manifest that breaks the rules (the flake check modules-bad): a heavy
// import, a name that is not its folder's, a module it needs that doesn't
// exist, a dependency the table doesn't have. The panel's own name must not
// count as the module's.
import QtQuick
import qs.registry
import qs.services

ModuleSpec {
    panels: PanelSpec {
        name: "probe"
    }
    name: "other"
    needs: ["ghost"]
    deps: ["cava", "nosuchtool"]
}
