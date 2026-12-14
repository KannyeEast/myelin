// A module that needs another, in single quotes, and two panels in a list
// (the flake check modules-allow)
import qs.registry

ModuleSpec {
    name: "alpha"
    needs: ['probe']
    panels: [
        PanelSpec {
            name: "alpha"
            view: Qt.resolvedUrl("AlphaView.qml")
        },
        PanelSpec {
            name: "alpha_two"
            view: Qt.resolvedUrl( "AlphaView.qml" )
        }
    ]
}
