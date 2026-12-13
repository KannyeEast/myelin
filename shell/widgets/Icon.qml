import QtQuick
import QtQuick.Shapes

import qs.theme

// A line icon: one of the Icons paths (Lucide, on a 24x24 grid), scaled to
// the item's size (Theme.iconSize unless set) and stroked in color. The stroke scales
// with it: 2 on the grid is 1.33 px at 16. The box stays the same whatever
// the path, so swapping paths (play/pause) never moves a layout.
Item {
    id: root

    // An Icons property, e.g. Icons.wifiOff
    required property string path
    property color color: Theme.inkDim
    // On the 24 grid
    property real strokeWidth: 2

    implicitWidth: Theme.iconSize
    implicitHeight: Theme.iconSize

    Shape {
        width: 24
        height: 24
        preferredRendererType: Shape.CurveRenderer
        transform: Scale {
            xScale: root.width / 24
            yScale: root.height / 24
        }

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
}
