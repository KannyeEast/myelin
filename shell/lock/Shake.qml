import QtQuick

import qs.theme

// A wrong password's shake, as an item's transform (the field, the ring):
// run() moves it lockShake out, back past the middle, out and home, two
// shakes over lockShakeDuration.
Translate {
    id: root

    function run(): void {
        legs.restart();
    }

    readonly property SequentialAnimation legs: SequentialAnimation {
        NumberAnimation {
            target: root
            property: "x"
            to: Theme.lockShake
            duration: Theme.lockShakeDuration / 4
        }
        NumberAnimation {
            target: root
            property: "x"
            to: -Theme.lockShake
            duration: Theme.lockShakeDuration / 4
        }
        NumberAnimation {
            target: root
            property: "x"
            to: Theme.lockShake
            duration: Theme.lockShakeDuration / 4
        }
        NumberAnimation {
            target: root
            property: "x"
            to: 0
            duration: Theme.lockShakeDuration / 4
        }
    }
}
