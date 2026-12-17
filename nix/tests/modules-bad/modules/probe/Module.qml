// A manifest that breaks the rules (the flake check modules-bad): a heavy
// import, a name that is not its folder's, a module it needs that doesn't
// exist, a dependency the table doesn't have, panels whose name or view,
// bar parts whose name or part and peek kinds whose content gen.py refuses.
// The panel's own name must not count as the module's.
import QtQuick
import qs.registry
import qs.services

ModuleSpec {
    panels: [
        // No view
        PanelSpec {
            name: "probe"
        },
        // Another module's panel's id (the tray's), and a view that doesn't exist
        PanelSpec {
            name: "tray"
            view: Qt.resolvedUrl("TraysView.qml")
        },
        // A view in another form, and a name another module's panel has
        PanelSpec {
            name: "shared"
            view: "SharedView.qml"
        },
        // A view that is no file beside the manifest
        PanelSpec {
            name: "pathy"
            view: Qt.resolvedUrl("../x.qml")
        },
        // No name
        PanelSpec {
            view: Qt.resolvedUrl("ProbeService.qml")
        }
    ]
    barParts: [
        // No name
        BarPartSpec {
            part: Qt.resolvedUrl("ProbeService.qml")
        },
        // A core part's name, and a part that doesn't exist
        BarPartSpec {
            name: "clock"
            part: Qt.resolvedUrl("ClockPart.qml")
        },
        // A part that is no file beside the manifest
        BarPartSpec {
            name: "pathy"
            part: Qt.resolvedUrl("../island/bar/BarPart.qml")
        },
        // No part, and a name another module's part has
        BarPartSpec {
            name: "shared"
        }
    ]
    peeks: [
        // Content that doesn't exist
        PeekSpec {
            kind: "ghost"
            content: Qt.resolvedUrl("GhostPeek.qml")
        },
        // Content in another form, without a kind
        PeekSpec {
            content: "ProbePeek.qml"
        },
        // Content that is no file beside the manifest
        PeekSpec {
            kind: "pathy"
            content: Qt.resolvedUrl("../island/PeekContent.qml")
        }
    ]
    name: "other"
    needs: ["ghost"]
    deps: ["cava", "nosuchtool"]
}
