// Tray: the apps' status icons (Tray.qml, Quickshell's SystemTray) as a part
// of the bar that folds into `+n` (TrayPart, with the mic glyph while an app
// records), the list of the icons the bar has no room for (TrayView, no
// default dock section) and the `tray` IPC target (Main.qml).
import QtQuick

import qs.registry

ModuleSpec {
    name: "tray"
    deps: ["qtquick-effects"]
    settings: [
        Key {
            key: "tray.enable"
            value: true
            label: "Tray"
            doc: "the tray: the bar's `tray` part, the tray list and `myelin ipc call tray list`. `false` "
                + "turns it off; off at start, the shell never registers with the session's tray (the "
                + "status notifier watcher), so another bar's tray can take it; turned off at run time, it "
                + "stays registered until the shell restarts. The mic glyph (`sound.mic`) is drawn in the "
                + "tray part, so it goes too."
        },
        Key {
            key: "tray.hide"
            value: []
            element: "string"
            label: "Hidden items"
            doc: "tray items not shown, by id or title (any case; `myelin ipc call tray list` shows both)."
        },
        Key {
            key: "bar.tray.tint"
            value: "accent"
            oneOf: ["accent", "mono", "color"]
            label: "Tray icons"
            doc: "`\"accent\"` draws the tray icons and the mic glyph (`sound.mic`) in the accent colour, "
                + "`\"mono\"` in the dim text colour (the icons: their own colours under the pointer and while "
                + "an item asks for attention; drawn by a shader, so the software renderer shows them in "
                + "colour); `\"color\"` the icons always in their own colours, the glyph in the text colour."
        },
        Key {
            key: "bar.tray.max"
            value: 6
            min: 0
            integer: true
            label: "Tray icons on the bar"
            doc: "most tray icons on the bar (a whole number; the mic glyph doesn't count); the others fold "
                + "into `+n`. `0`: no count limit, they fold only when the bar would pass 60 % of the output."
        }
    ]
    panels: [
        PanelSpec {
            name: "tray"
            title: "Tray"
            icon: "inbox"
            group: ""
            order: 10
            view: Qt.resolvedUrl("TrayView.qml")
        }
    ]
    barParts: [
        BarPartSpec {
            name: "tray"
            zone: "right"
            order: 20
            folds: true
            part: Qt.resolvedUrl("TrayPart.qml")
        }
    ]
}
