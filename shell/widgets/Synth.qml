import QtQuick

import qs.theme

// Decoration behind the bar's clock: an LED panel of small dots, lit from the
// middle row outwards. Runs on its own, it does not follow the audio.
Canvas {
    id: root

    property bool running: false
    property real phase: 0

    opacity: running ? 1 : 0

    Behavior on opacity {
        NumberAnimation {
            duration: Theme.fadeInDuration
        }
    }

    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        const gap = 6;
        const columns = Math.floor(width / gap);
        const rows = Math.floor((height - 8) / gap);
        const left = (width - (columns - 1) * gap) / 2;
        const top = (height - (rows - 1) * gap) / 2;
        ctx.fillStyle = Theme.accent;
        for (let c = 0; c < columns; c++) {
            const t = c / (columns - 1);
            const wave = Math.sin(t * 9 + phase * 1.6) + Math.sin(t * 19 - phase * 2.2) + Math.sin(t * 31 + phase * 2.9);
            const lit = (0.5 + wave / 6) * Math.sin(t * Math.PI) * rows / 2;
            for (let r = 0; r < rows; r++) {
                const on = Math.max(0, Math.min(1, lit - Math.abs(r - (rows - 1) / 2) + 0.5));
                ctx.globalAlpha = 0.05 + 0.36 * on;
                ctx.beginPath();
                ctx.arc(left + c * gap, top + r * gap, 1.2, 0, 2 * Math.PI);
                ctx.fill();
            }
        }
    }

    FrameAnimation {
        running: root.running
        onTriggered: {
            root.phase += frameTime;
            root.requestPaint();
        }
    }
}
