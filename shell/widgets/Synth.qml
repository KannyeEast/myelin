import QtQuick

import qs.services
import qs.theme

// The bar's synth: columns of up to four dots rising from the bar's bottom
// edge across its free space, following the output's spectrum (Spectrum,
// from cava). Stereo: the left channel left of the centre, the right channel
// right of it, each with its low end next to the centre. A soft mask fades
// the dots out before every zone and the centre (no box anywhere); BarView
// sets its edges from the zones' live widths, so a caption, a wider clock or
// more tray icons push it back.
//
// Drawn only while audio plays: fades in (Theme.synthFadeIn) at the first
// frame with sound and out (Theme.synthFadeOut) at the first silent one,
// keeping its last frame while it fades. One repaint per cava frame (at most
// 30 a second), none while it is hidden or not running.
Canvas {
    id: root

    // True while the synth may show (bar open, bar.synth, full motion, the
    // media module on): only then does Spectrum (cava) run. Off: gone at
    // once, no fade.
    property bool running: false
    // The mask's edges, in this item's x: where the left zone ends, where the
    // right one starts, and half the width of what sits in the centre
    property real leftEnd: 0
    property real rightStart: width
    property real centreHalf: 0

    // The frame drawn: Spectrum's bars as they last came with sound
    property var frame: []
    // Showing (or fading in): a frame with sound came, silence hasn't yet
    property bool sounding: false

    // Columns and rows of dots (design: 5 px apart, rows 4 px apart, the
    // lowest 6 px above the bottom edge, island.scale applied)
    readonly property real columnGap: Theme.synthColumnGap
    readonly property real rowGap: Theme.synthRowGap
    readonly property real bottomInset: Theme.synthInset
    readonly property int rows: 4
    readonly property real dotRadius: Theme.synthDotRadius
    // A lit dot's alpha (the design's 0.75)
    readonly property real strength: 0.75
    // The mask: nothing this close to a zone or the centre, then a ramp
    // this long up to full
    readonly property real clearGap: Theme.barGroupGap
    readonly property real ramp: Theme.synthRamp

    opacity: 0
    // Also while a frame waits to be drawn at the start of a fade-in
    visible: sounding || opacity > 0

    Binding {
        target: Spectrum
        property: "wanted"
        value: root.running
    }

    // Takes a new frame from Spectrum. Takes var: Spectrum's list<real>
    // has no array methods for the linter.
    function take(bars: var): void {
        if (bars.length === 0) {
            if (sounding) {
                sounding = false;
                fadeIn.stop();
                fadeOut.restart();
            }
            return;
        }
        let loud = false;
        const next = [];
        for (let i = 0; i < bars.length; i++) {
            next.push(bars[i]);
            loud = loud || bars[i] > 0;
        }
        // The first silent frame (cava's levels have fallen to nothing)
        // starts the fade-out at once, drawn as the last frame; the second of
        // silent frames cava sends before it sleeps never brings the synth in
        if (!loud) {
            if (sounding) {
                frame = next;
                requestPaint();
                sounding = false;
                fadeIn.stop();
                fadeOut.restart();
            }
            return;
        }
        frame = next;
        if (!sounding) {
            sounding = true;
            fadeOut.stop();
            fadeIn.restart();
        }
        requestPaint();
    }

    onRunningChanged: {
        if (running) {
            take(Spectrum.bars);
            return;
        }
        fadeIn.stop();
        fadeOut.stop();
        sounding = false;
        opacity = 0;
    }

    // While visible, a moved mask is drawn at once (frames stop during the
    // fade-out)
    function relayout(): void {
        if (visible)
            requestPaint();
    }
    onWidthChanged: relayout()
    onHeightChanged: relayout()
    onLeftEndChanged: relayout()
    onRightStartChanged: relayout()
    onCentreHalfChanged: relayout()

    Connections {
        target: Spectrum
        enabled: root.running

        function onBarsChanged(): void {
            root.take(Spectrum.bars);
        }
    }

    NumberAnimation {
        id: fadeIn

        target: root
        property: "opacity"
        to: 1
        duration: Theme.synthFadeIn
        easing.type: Easing.OutCubic
    }

    NumberAnimation {
        id: fadeOut

        target: root
        property: "opacity"
        to: 0
        duration: Theme.synthFadeOut
        easing.type: Easing.InOutCubic
    }

    // `bands` (low to high) stretched over t 0..1
    function level(bands: var, t: real): real {
        if (bands.length === 0)
            return 0;
        if (bands.length === 1)
            return bands[0];
        const x = Math.max(0, Math.min(1, t)) * (bands.length - 1);
        const i = Math.min(bands.length - 2, Math.floor(x));
        return bands[i] + (bands[i + 1] - bands[i]) * (x - i);
    }

    // One side's columns: `inner` and `outer` are the distances from the
    // centre where its mask is zero; `dir` -1 for the left side, 1 for the
    // right
    function drawSide(ctx: var, bands: var, inner: real, outer: real, dir: int): void {
        const centre = width / 2;
        const span = outer - inner;
        if (span <= 0)
            return;
        const base = height - bottomInset;
        for (let d = columnGap / 2; d < outer; d += columnGap) {
            if (d <= inner)
                continue;
            const mask = Math.min(1, (d - inner) / ramp, (outer - d) / ramp);
            const lit = Math.max(1, level(bands, (d - inner) / span) * rows);
            const x = centre + dir * d;
            for (let r = 0; r < rows; r++) {
                const on = Math.min(1, lit - r);
                if (on <= 0)
                    break;
                ctx.globalAlpha = strength * on * mask;
                ctx.beginPath();
                ctx.arc(x, base - r * rowGap, dotRadius, 0, 2 * Math.PI);
                ctx.fill();
            }
        }
    }

    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        const bars = frame;
        if (bars.length === 0)
            return;
        // Left half: high to low towards the centre (cava turns the left
        // channel around); right half: low to high away from it. A single
        // band serves both sides; with an odd count the middle one is left out.
        const half = Math.floor(bars.length / 2);
        const left = half > 0 ? bars.slice(0, half).reverse() : bars;
        const right = half > 0 ? bars.slice(bars.length - half) : bars;
        const centre = width / 2;
        const inner = centreHalf + clearGap;
        ctx.fillStyle = Theme.accentInk;
        drawSide(ctx, left, inner, centre - leftEnd - clearGap, -1);
        drawSide(ctx, right, inner, rightStart - clearGap - centre, 1);
    }
}
