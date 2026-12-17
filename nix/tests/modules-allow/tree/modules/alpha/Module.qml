// A module that needs another, in single quotes, two panels in a list, a bar
// part in a list and a wide peek kind with its content (the flake check
// modules-allow)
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
    barParts: [
        BarPartSpec {
            name: "alpha_dot"
            zone: "left"
            part: Qt.resolvedUrl( "AlphaPart.qml" )
        }
    ]
    peeks: PeekSpec {
        kind: "alpha"
        shape: "wide"
        content: Qt.resolvedUrl('AlphaPeek.qml')
    }
}
