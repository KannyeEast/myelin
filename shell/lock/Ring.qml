import QtQuick

import qs.services
import qs.theme
import qs.widgets

// swaylock's indicator (lock.input "ring"): a ring around a filled circle with
// a lock glyph in it. Each typed character lights a short arc at a random
// place (accent), a removed one in bad; the arc goes out after a second
// without typing. While PAM checks the password the ring and the glyph are
// accent, after a rejection bad, and it shakes twice; the words go to the
// line under it (LockContent).
Item {
    id: root

    // What it shows: the Lock service, or LeaveCurtain's still copy of it
    property var source: Lock

    readonly property string mode: source.state
    readonly property color ringColor: mode === "verifying" || mode === "success" ? Theme.accentInk : mode === "wrong" ? Theme.bad : Theme.borderSolid
    readonly property color glyphColor: mode === "verifying" || mode === "success" ? Theme.accentInk : mode === "wrong" ? Theme.bad : Theme.inkDim
    // Where the highlight starts (radians) and whether it shows
    property real angle: 0
    property bool lit: false

    implicitWidth: Theme.lockRingSize
    implicitHeight: Theme.lockRingSize

    transform: Translate {
        id: shift
    }

    // Two shakes: out, back past the middle, out, home
    SequentialAnimation {
        id: shake

        NumberAnimation {
            target: shift
            property: "x"
            to: Theme.lockShake
            duration: Theme.lockShakeDuration / 4
        }
        NumberAnimation {
            target: shift
            property: "x"
            to: -Theme.lockShake
            duration: Theme.lockShakeDuration / 4
        }
        NumberAnimation {
            target: shift
            property: "x"
            to: Theme.lockShake
            duration: Theme.lockShakeDuration / 4
        }
        NumberAnimation {
            target: shift
            property: "x"
            to: 0
            duration: Theme.lockShakeDuration / 4
        }
    }

    Connections {
        target: root.source

        function onStrokesChanged(): void {
            root.angle = Math.random() * 2 * Math.PI;
            root.lit = true;
            fade.restart();
        }
        function onStateChanged(): void {
            if (root.source.state === "wrong")
                shake.restart();
        }
    }

    Timer {
        id: fade

        interval: 1000
        onTriggered: root.lit = false
    }

    Canvas {
        id: canvas

        anchors.fill: parent

        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            const w = Theme.lockRingWidth;
            const c = width / 2;
            const r = c - w / 2;
            ctx.beginPath();
            ctx.arc(c, c, r, 0, 2 * Math.PI);
            ctx.fillStyle = Theme.surfaceSolid;
            ctx.fill();
            ctx.lineWidth = w;
            ctx.strokeStyle = root.ringColor;
            ctx.stroke();
            if (root.lit && root.mode !== "verifying" && root.mode !== "wrong" && root.mode !== "success") {
                ctx.beginPath();
                ctx.arc(c, c, r, root.angle, root.angle + Math.PI / 3);
                ctx.strokeStyle = root.source.lastBackspace ? Theme.bad : Theme.accentInk;
                ctx.stroke();
            }
        }
    }

    // Repaints on anything the drawing reads
    readonly property var drawn: [ringColor, angle, lit, source.lastBackspace, Theme.surfaceSolid, Theme.accentInk, Theme.bad, width]
    onDrawnChanged: canvas.requestPaint()

    Icon {
        anchors.centerIn: parent
        path: Icons.lock
        color: root.glyphColor
    }
}
