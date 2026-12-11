import QtQuick

import qs.services
import qs.theme

// Decoration behind the bar's clock: an LED panel of small dots, lit from the
// middle row outwards. Shown with bar.synth; each column's height follows the
// output's spectrum (Spectrum, from cava): low frequencies in the centre, high
// ones at the edges, the left channel on the left. Silent: dim dots, middle row
// faintly lit.
Canvas {
    id: root

    // True while on screen: only then does Spectrum run
    property bool running: false

    Binding {
        target: Spectrum
        property: "wanted"
        value: root.running
    }

    // Spectrum's bars stretched over the columns, t 0..1 from left to right
    function level(bars: list<real>, t: real): real {
        if (bars.length === 0)
            return 0;
        if (bars.length === 1)
            return bars[0];
        const x = t * (bars.length - 1);
        const i = Math.min(bars.length - 2, Math.floor(x));
        return bars[i] + (bars[i + 1] - bars[i]) * (x - i);
    }

    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        const gap = 6;
        const columns = Math.floor(width / gap);
        const rows = Math.floor((height - 8) / gap);
        if (columns < 2 || rows < 1)
            return;
        const left = (width - (columns - 1) * gap) / 2;
        const top = (height - (rows - 1) * gap) / 2;
        const bars = Spectrum.bars;
        ctx.fillStyle = Theme.accent;
        for (let c = 0; c < columns; c++) {
            const lit = level(bars, c / (columns - 1)) * rows / 2;
            for (let r = 0; r < rows; r++) {
                const on = Math.max(0, Math.min(1, lit - Math.abs(r - (rows - 1) / 2) + 0.5));
                ctx.globalAlpha = 0.05 + 0.36 * on;
                ctx.beginPath();
                ctx.arc(left + c * gap, top + r * gap, 1.2, 0, 2 * Math.PI);
                ctx.fill();
            }
        }
    }

    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    // One repaint per cava frame; none while it is silent
    Connections {
        target: Spectrum

        function onBarsChanged(): void {
            root.requestPaint();
        }
    }
}
