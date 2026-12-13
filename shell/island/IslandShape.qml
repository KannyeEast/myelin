import QtQuick
import QtQuick.Effects
import QtQuick.Shapes

import qs.services
import qs.theme

// The island's outline (design v2 "Anatomy", "Dock shape D"): one shape in
// the surface colour for the header (rest notch, peek or bar), with the dock
// as a lip under the bar; the open panel's sunken frame rising into a tab
// around its dock icon; the line between bar and dock; one shadow under all
// of it, with a thin dark outline around the shape in Adwaita's set.
//
// The paths are a pure function of the properties below; IslandBody animates
// them. Hanging from the top edge (headerY 0), the header is an edge sheet:
// square top, concave fillets where it meets the edge. Floating (headerY
// floatGap), all its corners are rounded. The lip hangs from the header's
// flat bottom with concave shoulders, its sides and corners clamped to the
// header, so the outline never crosses itself while the header narrows.
//
// The item is as wide as the header and its fillets, as tall as the outline
// from one px above the top edge (`pad`): IslandBody places it so the edge
// is at its y = pad. The shadow is a sibling of the outline, never a
// layer.effect on it or this item (the software renderer then draws none of
// it).
Item {
    id: root

    // The header's box: size, distance from the top edge, corner radius
    property real headerW: 0
    property real headerH: 0
    property real headerY: 0
    property real cornerR: 0
    // The concave fillets at the top edge (0 when floating)
    property real filletR: 0
    // The lip under the header: the width it wants (dock or panel) and its
    // depth (dock, frame and the frame's inset)
    property real lipW: 0
    property real lipDepth: 0
    // The frame of the open panel (0: no frame) and its tab: its centre from
    // the island's centre line, how far it rises above the frame (0: no tab)
    property real frameH: 0
    property real tabX: 0
    property real tabRise: 0

    readonly property int pad: 1
    // The lip's width as drawn (it never sticks out of the header)
    readonly property real lipWidth: geometry.lipW

    width: headerW + 2 * filletR + 2 * pad
    height: pad + headerY + headerH + lipDepth + pad

    readonly property var geometry: shape(headerW, headerH, headerY, cornerR, filletR, lipW, lipDepth, frameH, tabX, tabRise)

    function clamp(v: real, lo: real, hi: real): real {
        return Math.max(lo, Math.min(hi, v));
    }

    // An elliptic arc to (x, y), or a line where a radius is about 0 (an SVG
    // arc divides by its radii). sweep 1 turns clockwise (a convex corner of
    // this clockwise outline), 0 counter-clockwise (a concave fillet).
    function arc(rx: real, ry: real, sweep: int, x: real, y: real): string {
        if (rx < 0.01 || ry < 0.01)
            return ` L ${x} ${y}`;
        return ` A ${rx} ${ry} 0 0 ${sweep} ${x} ${y}`;
    }

    function shape(hw: real, hh: real, hy: real, cr: real, fr: real, lw: real, depth: real, fh: real, tx: real, rise: real): var {
        // A lip without width has no depth either (it would be a spike)
        const ld = lw >= 1 ? depth : 0;
        // The stroke lies inside the outline: its edges are drawn half a px in
        const h = 0.5;
        // The centre line (this item's, from the inputs alone: its width
        // may not have caught up while they change)
        const cx = pad + fr + hw / 2;
        // 0 hanging from the edge .. 1 floating
        const q = clamp(hy / Theme.floatGap, 0, 1);
        const yBo = pad + hy + hh;
        const yB = yBo - h;
        const L = cx - hw / 2 + h;
        const R = cx + hw / 2 - h;
        // Hanging, the top runs one px above the edge, so its stroke is out
        // of sight
        const y0 = pad + hy + h - (1 - q) * (1 + h);
        const side = Math.max(0, yB - y0);

        // Top corners: the fillets give way to rounded corners as the header
        // floats down; only one of the two is drawn at a time
        const convex = clamp(q * cr - fr, 0, side / 2);
        const concave = Math.max(0, fr - q * cr);

        // The lip sits on the header's flat bottom. Its shoulders take room
        // from the bottom corners as it grows, never more than the header has.
        const attach = clamp(ld / Theme.lipShoulderHeight, 0, 1);
        const rFree = Math.min(cr, hw / 2, side / 2);
        const rLip = clamp((hw - lw) / 2 - Theme.lipShoulderWidth, 0, rFree);
        const rc = rFree + (rLip - rFree) * attach;
        const flat = Math.max(0, hw - 2 * rc);
        const sw = clamp((flat - lw) / 2, 0, Theme.lipShoulderWidth);
        const lipW = Math.max(0, Math.min(lw, flat - 2 * sw));
        const sh = Math.min(Theme.lipShoulderHeight, ld);
        const lr = Math.min(Theme.lipRadius, Math.max(0, ld - sh), lipW / 2);
        const lipL = cx - lipW / 2 + h;
        const lipR = cx + lipW / 2 - h;
        const yL = yBo + ld - h;

        const topR = Math.max(convex, concave);
        const topV = convex > 0 ? convex : Math.min(concave, Math.max(0, side - rc));
        const topSweep = convex > 0 ? 1 : 0;
        const xTL = L + convex - concave;
        const xTR = R - convex + concave;

        let outline = `M ${xTL} ${y0} L ${xTR} ${y0}`;
        outline += arc(topR, topV, topSweep, R, y0 + topV);
        outline += ` L ${R} ${yB - rc}` + arc(rc, rc, 1, R - rc, yB);
        outline += ` L ${lipR + sw} ${yB}` + arc(sw, sh, 0, lipR, yB + sh);
        outline += ` L ${lipR} ${yL - lr}` + arc(lr, lr, 1, lipR - lr, yL);
        outline += ` L ${lipL + lr} ${yL}` + arc(lr, lr, 1, lipL, yL - lr);
        outline += ` L ${lipL} ${yB + sh}` + arc(sw, sh, 0, lipL - sw, yB);
        outline += ` L ${L + rc} ${yB}` + arc(rc, rc, 1, L, yB - rc);
        outline += ` L ${L} ${y0 + topV}` + arc(topR, topV, topSweep, xTL, y0) + " Z";

        // The frame: inset in the lip, its tab rising towards the bar around
        // the open icon, with concave fillets where tab and frame meet
        let frame = "";
        const fL = lipL - h + Theme.frameInset;
        const fR = lipR + h - Theme.frameInset;
        if (fh >= 0.5 && ld > 0 && fR - fL >= 1) {
            const fB = yBo + ld - Math.min(Theme.frameInset, fh);
            const fT = fB - fh;
            const rF = Math.min(Theme.frameRadius, fh / 2, Math.max(0, fR - fL) / 2);
            const r0 = clamp(rise, 0, fT - yBo);
            const f0 = Math.min(Theme.tabFillet, r0 / 2);
            const tw = Theme.tabWidth;
            const lo = fL + rF + f0 + tw / 2;
            const hi = fR - rF - f0 - tw / 2;
            // The tab sinks into the frame as a side of it comes within a
            // tab's width (a closing lip narrowing past the open icon),
            // instead of being pushed along by that side
            const room = Math.min(cx + tx - lo, hi - cx - tx);
            const up = lo <= hi ? r0 * clamp(room / tw, 0, 1) : 0;
            const f = Math.min(f0, up / 2);
            const tc = clamp(cx + tx, lo, Math.max(lo, hi));
            const tr = Math.min(Theme.tabRadius, Math.max(0, up - f), tw / 2);
            const tL = tc - tw / 2;
            const tR = tc + tw / 2;
            const tT = fT - up;

            frame = `M ${fL + rF} ${fT}`;
            if (up > 0) {
                frame += ` L ${tL - f} ${fT}` + arc(f, f, 0, tL, fT - f);
                frame += ` L ${tL} ${tT + tr}` + arc(tr, tr, 1, tL + tr, tT);
                frame += ` L ${tR - tr} ${tT}` + arc(tr, tr, 1, tR, tT + tr);
                frame += ` L ${tR} ${fT - f}` + arc(f, f, 0, tR + f, fT);
            }
            frame += ` L ${fR - rF} ${fT}` + arc(rF, rF, 1, fR, fT + rF);
            frame += ` L ${fR} ${fB - rF}` + arc(rF, rF, 1, fR - rF, fB);
            frame += ` L ${fL + rF} ${fB}` + arc(rF, rF, 1, fL, fB - rF);
            frame += ` L ${fL} ${fT + rF}` + arc(rF, rF, 1, fL + rF, fT) + " Z";
        }

        return {
            outline: outline,
            frame: frame,
            lipW: lipW,
            lipL: lipL - h,
            barBottom: yBo
        };
    }

    // The shadow: a blurred black copy of the outline, offset down, under it.
    // The source keeps the outline drawn; it is hidden itself, so the outline
    // shows once.
    ShaderEffectSource {
        id: shadowSource

        anchors.fill: outline
        sourceItem: outline
        visible: false
        live: Settings.islandShadow
    }

    MultiEffect {
        x: outline.x
        y: outline.y + Theme.shadowOffset
        width: outline.width
        height: outline.height
        visible: Settings.islandShadow
        source: shadowSource
        blurEnabled: true
        blurMax: Theme.shadowBlur
        blur: 1
        brightness: -1
        opacity: Theme.shadow.a
    }

    // The shadow's outline (Theme.shadowOutline, transparent in the classic
    // set): the outline's path stroked 3 px wide under the shape, so 1 px of
    // it shows outside the shape's own 1 px border (centred on the path)
    Shape {
        anchors.fill: outline
        visible: Settings.islandShadow && Theme.shadowOutline.a > 0
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: "transparent"
            strokeColor: Theme.shadowOutline
            strokeWidth: 3

            PathSvg {
                path: root.geometry.outline
            }
        }
    }

    // No children: the shadow's source is exactly the outline. Shape's
    // default synchronous processing keeps the path in step with the morph.
    Shape {
        id: outline

        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: Theme.surface
            strokeColor: Theme.border
            strokeWidth: 1

            PathSvg {
                path: root.geometry.outline
            }
        }

        ShapePath {
            fillColor: Theme.sunken
            // No stroke
            strokeWidth: -1

            PathSvg {
                path: root.geometry.frame
            }
        }
    }

    // The line between bar and dock: inset Theme.separatorInset from the
    // lip's sides, faded at both ends; shown as the lip comes out
    Item {
        x: root.geometry.lipL + Theme.separatorInset
        y: root.geometry.barBottom - (Theme.separator === "groove" ? 1 : 0)
        width: Math.max(0, root.geometry.lipW - 2 * Theme.separatorInset)
        height: Theme.separator === "groove" ? 2 : 1
        visible: width > 0 && root.lipDepth > 0
        opacity: Math.min(1, root.lipDepth / Theme.lipShoulderHeight)

        Repeater {
            model: Theme.separator === "groove" ? [Theme.grooveDark, Theme.grooveLight] : [Theme.separatorHairline]

            Rectangle {
                id: line

                required property color modelData
                required property int index

                y: index
                width: parent.width
                height: 1

                gradient: Gradient {
                    orientation: Gradient.Horizontal

                    GradientStop {
                        position: 0
                        color: Qt.alpha(line.modelData, 0)
                    }
                    GradientStop {
                        position: 0.14
                        color: line.modelData
                    }
                    GradientStop {
                        position: 0.86
                        color: line.modelData
                    }
                    GradientStop {
                        position: 1
                        color: Qt.alpha(line.modelData, 0)
                    }
                }
            }
        }
    }
}
