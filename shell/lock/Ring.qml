import QtQuick

import qs.services
import qs.theme
import qs.widgets

// swaylock's indicator: a ring around a filled circle. Each typed character
// lights a short arc at a random place (accent), a removed one in bad; the
// arc goes out after a second without typing. While PAM checks the password
// the ring and its text are accent ("Verifying"), after a rejection bad
// ("Wrong"); Escape shows "Cleared".
Item {
    id: root

    readonly property string mode: Lock.state
    readonly property color ringColor: mode === "verifying" ? Theme.accentInk : mode === "wrong" ? Theme.bad : Theme.borderSolid
    readonly property color textColor: mode === "verifying" ? Theme.accentInk : mode === "wrong" ? Theme.bad : Theme.inkDim
    // Where the highlight starts (radians) and whether it shows
    property real angle: 0
    property bool lit: false

    implicitWidth: Theme.lockRingSize
    implicitHeight: Theme.lockRingSize

    Connections {
        target: Lock

        function onStrokesChanged(): void {
            root.angle = Math.random() * 2 * Math.PI;
            root.lit = true;
            fade.restart();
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
            if (root.lit && root.mode !== "verifying" && root.mode !== "wrong") {
                ctx.beginPath();
                ctx.arc(c, c, r, root.angle, root.angle + Math.PI / 3);
                ctx.strokeStyle = Lock.lastBackspace ? Theme.bad : Theme.accentInk;
                ctx.stroke();
            }
        }
    }

    // Repaints on anything the drawing reads
    readonly property var drawn: [ringColor, angle, lit, Lock.lastBackspace, Theme.surfaceSolid, Theme.accentInk, Theme.bad, width]
    onDrawnChanged: canvas.requestPaint()

    Label {
        anchors.centerIn: parent
        width: parent.width - 2 * Theme.lockRingWidth
        horizontalAlignment: Text.AlignHCenter
        text: root.mode === "verifying" ? "Verifying" : root.mode === "wrong" ? "Wrong" : root.mode === "cleared" ? "Cleared" : ""
        color: root.textColor
        font.pixelSize: Theme.lockTextSize
    }
}
