.pragma library

// sRGB <-> OKLab (Björn Ottosson's matrices, as libadwaita's
// adw-color-utils.c has them). Channels are 0..1; the sRGB transfer curve
// is applied and removed here, so callers pass and get ordinary sRGB.
//
// toOklab(r, g, b) -> [L, a, b]; toSrgb(L, a, b) -> [r, g, b], not clamped
// (a colour outside sRGB comes back below 0 or above 1).

function toLinear(v) {
    return v >= 0.04045 ? Math.pow((v + 0.055) / 1.055, 2.4) : v / 12.92;
}

function fromLinear(v) {
    return v > 0.0031308 ? 1.055 * Math.pow(v, 1 / 2.4) - 0.055 : 12.92 * v;
}

function toOklab(r, g, b) {
    const lr = toLinear(r);
    const lg = toLinear(g);
    const lb = toLinear(b);
    const l = Math.cbrt(0.4122214708 * lr + 0.5363325363 * lg + 0.0514459929 * lb);
    const m = Math.cbrt(0.2119034982 * lr + 0.6806995451 * lg + 0.1073969566 * lb);
    const s = Math.cbrt(0.0883024619 * lr + 0.2817188376 * lg + 0.6299787005 * lb);
    return [0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s, 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s, 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s];
}

function toSrgb(L, a, b) {
    const l = Math.pow(L + 0.3963377774 * a + 0.2158037573 * b, 3);
    const m = Math.pow(L - 0.1055613458 * a - 0.0638541728 * b, 3);
    const s = Math.pow(L - 0.0894841775 * a - 1.2914855480 * b, 3);
    return [fromLinear(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s), fromLinear(-1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s), fromLinear(-0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s)];
}

function clamp01(v) {
    return Math.min(1, Math.max(0, v));
}

// libadwaita's standalone colour (adw_rgba_to_standalone): a colour made to
// stand alone on the window's background as text, an icon or a line. Its
// OKLab lightness is raised to at least 0.85 on a dark style, lowered to at
// most 0.5 on a light one; hue and chroma stay; then each channel is clamped
// to 0..1. Returns [r, g, b].
function standalone(r, g, b, dark) {
    const lab = toOklab(r, g, b);
    const L = dark ? Math.max(lab[0], 0.85) : Math.min(lab[0], 0.5);
    return toSrgb(L, lab[1], lab[2]).map(clamp01);
}
