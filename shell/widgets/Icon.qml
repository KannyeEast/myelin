import QtQuick
import QtQuick.Shapes

import qs.theme

// A line icon: an SVG path on a 16x16 grid, tinted with color.
Shape {
    id: root

    required property string path
    property color color: Theme.textDim
    property real strokeWidth: 1.4

    implicitWidth: 16
    implicitHeight: 16
    preferredRendererType: Shape.CurveRenderer

    ShapePath {
        strokeColor: root.color
        strokeWidth: root.strokeWidth
        fillColor: "transparent"
        capStyle: ShapePath.RoundCap
        joinStyle: ShapePath.RoundJoin

        PathSvg {
            path: root.path
        }
    }
}
