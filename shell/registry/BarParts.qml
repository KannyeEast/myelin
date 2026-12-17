pragma Singleton

import QtQuick
import Quickshell

import qs.generated

// The bar's parts, each a BarPartSpec: the names bar.left, bar.center and
// bar.right take (Settings), those keys' defaults (CoreSettings), and which
// part shows a status and which folds (BarView). The core's parts are listed
// here (`core`; BarView draws them), each module's join them
// (ModuleSpec.barParts, through generated/Modules.qml; generated/PartViews.qml
// draws them while their module is on). nix/modules/gen.py reads the core's
// names from the `name: "<x>"` literals below: keep them plain literals.
// Imports only QtQuick, Quickshell and the generated module list, like
// Views.qml: Settings imports this folder, also in the Nix build's settings
// check.
Singleton {
    id: root

    readonly property list<BarPartSpec> core: [
        BarPartSpec {
            name: "workspaces"
            zone: "left"
            order: 10
        },
        BarPartSpec {
            name: "clock"
            zone: "center"
            order: 10
        },
        BarPartSpec {
            name: "layout"
            zone: "right"
            order: 10
        },
        BarPartSpec {
            name: "tray"
            zone: "right"
            order: 20
            folds: true
        },
        BarPartSpec {
            name: "battery"
            zone: "right"
            order: 30
            status: true
        }
    ]

    // The core's parts, then the modules' in folder order
    readonly property var all: Array.from(Modules.all).reduce((specs, m) => specs.concat(Array.from(m.barParts)), Array.from(core))
    // Their names, in that order
    readonly property var names: all.map(p => p.name)
    // The core's names alone
    readonly property var coreNames: Array.from(core).map(p => p.name)

    // The part that folds into a `+n` chip when its zone has no room ("":
    // none). The first one that asks; any other one doesn't fold
    // (`problems`).
    readonly property string folding: all.find(p => p.folds)?.name ?? ""

    // What is wrong with a part, one text each (printed once at start): a
    // second part that folds, a second backdrop part
    readonly property var problems: {
        const out = [];
        const folders = all.filter(p => p.folds);
        for (const p of folders.slice(1))
            out.push(`bar part ${p.name} folds too, but only ${folders[0].name} folds`);
        const backdrops = all.filter(p => p.zone === "backdrop");
        for (const p of backdrops.slice(1))
            out.push(`bar part ${p.name} is a backdrop too, but only ${backdrops[0].name} is one`);
        return out;
    }

    Component.onCompleted: Qt.callLater(() => {
        for (const p of root.problems)
            console.warn(`island: ${p}`);
    })

    // A part that shows a status (the battery): a divider sets it apart
    // from the others in its zone
    function isStatus(name: string): bool {
        return all.some(p => p.name === name && p.status);
    }

    // The default of a zone's key (bar.left, bar.center, bar.right): the
    // names of the parts in that zone, by `order`, then as listed. A plain
    // JS array: Settings' type check wants an array.
    function zoneDefault(zone: string): var {
        // Array.prototype.sort isn't stable here: the place in the list
        // breaks ties
        const keyed = all.map((p, i) => ({
                    p: p,
                    i: i
                })).filter(k => k.p.zone === zone);
        keyed.sort((a, b) => a.p.order - b.p.order || a.i - b.i);
        return keyed.map(k => k.p.name);
    }
}
