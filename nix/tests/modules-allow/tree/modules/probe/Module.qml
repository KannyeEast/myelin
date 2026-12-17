// A valid manifest in the other spellings QML allows: the registry under a
// qualifier, single-quoted strings (the flake check modules-allow)
import QtQuick
import qs.registry as R

R.ModuleSpec {
    name: 'probe'
    deps: ['cava']
    panels: R.PanelSpec {
        name: 'other'
        view: Qt.resolvedUrl('OtherView.qml')
    }
    barParts: R.BarPartSpec {
        name: 'meter'
        part: Qt.resolvedUrl('MeterPart.qml')
    }
}
