// Media: the media players (MPRIS) as a panel with a dock icon (the card
// for now playing with its seek bar, chips that pick the current player),
// the `media` IPC target, and whether a player plays (Bus.mediaPlaying, for
// idle.inhibitWhenPlaying).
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
        },
        Key {
            key: "media.players"
            value: 3
            min: 1
            max: 20
            integer: true
            label: "Player chips"
            doc: "how many players the media panel shows as chips (1 to 20); with more, a `+n` chip opens "
                + "the rest as a list."
        },
        Key {
            key: "media.ignore"
            value: []
            element: "string"
            label: "Ignored players"
            doc: "players never shown, by name in any case: an MPRIS player's identity (`Firefox`), "
                + "desktop entry or bus name (`kdeconnect` for org.mpris.MediaPlayer2.kdeconnect.*). An "
                + "ignored player is no current player for the `media` IPC target, keeps no media dock "
                + "icon under `dock.media` `\"auto\"` and doesn't hold the idle stages off."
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
