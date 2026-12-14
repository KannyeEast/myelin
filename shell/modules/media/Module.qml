// Media: the media players (MPRIS) as a panel with a dock icon (now playing,
// seek, the player chooser), the `media` IPC target, and whether a player
// plays (Bus.mediaPlaying, for idle.inhibitWhenPlaying).
import QtQuick

import qs.registry

ModuleSpec {
    name: "media"
    settings: [
        Key {
            key: "media.enable"
            value: true
            label: "Media"
            doc: "MPRIS: the Media panel and its dock icon, the `media` IPC target, and a playing player "
                + "holding the idle stages off (`idle.inhibitWhenPlaying`). `false` turns them off."
        }
    ]
    panels: [
        PanelSpec {
            name: "media"
            title: "Media"
            icon: "music"
            group: "listen"
            order: 20
            view: Qt.resolvedUrl("MediaView.qml")
        }
    ]
}
