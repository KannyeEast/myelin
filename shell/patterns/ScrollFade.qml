import QtQuick

import qs.theme

// Fades a scrolling list's cut edges into the panel: the top while it is
// scrolled down, the bottom while more is below. Declare it inside the
// Flickable or ListView and pass that as `flick`: it puts itself over the
// list, not into the scrolling content. A plain gradient from `ground`, the
// colour under the list: the panel's ground, or for a list in a card the
// card's colour over it (a shader would draw nothing in the software
// renderer). `size`: how far the fade reaches in (Theme.scrollFade; a list
// that shows part of a row at its edge fades all of that part).
Item {
    id: root

    required property Flickable flick
    property color ground: Theme.sunken
    property real size: Theme.scrollFade

    parent: flick
    anchors.fill: parent
    z: 1

    Rectangle {
        anchors.top: parent.top
        width: parent.width
        height: root.size
        visible: root.flick.contentY > root.flick.originY + 0.5
        gradient: Gradient {
            GradientStop {
                position: 0
                color: root.ground
            }
            GradientStop {
                position: 1
                color: "transparent"
            }
        }
    }

    Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width
        height: root.size
        visible: root.flick.contentY + root.flick.height < root.flick.originY + root.flick.contentHeight - 0.5
        gradient: Gradient {
            GradientStop {
                position: 0
                color: "transparent"
            }
            GradientStop {
                position: 1
                color: root.ground
            }
        }
    }
}
