pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.island
import qs.services
import qs.theme

// Wallpaper: a slideshow with the current one in the middle. Click a side to move.
PanelView {
    id: root

    function item(offset: int): var {
        const count = Wallpapers.items.length;
        return Wallpapers.items[(Wallpapers.current + offset + count) % count];
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.preferredHeight: 104
        spacing: 7

        Repeater {
            model: [-1, 0, 1]

            Rectangle {
                id: frame

                required property int modelData

                readonly property bool current: modelData === 0
                readonly property var wallpaper: root.item(modelData)

                Layout.fillWidth: true
                Layout.preferredWidth: current ? 16 : 10
                Layout.preferredHeight: current ? 104 : 66
                radius: 10
                border.width: current ? 2 : 0
                border.color: Theme.accent
                gradient: Gradient {
                    GradientStop {
                        position: 0
                        color: frame.wallpaper.top
                    }
                    GradientStop {
                        position: 1
                        color: frame.wallpaper.bottom
                    }
                }

                TapHandler {
                    onTapped: Wallpapers.setCurrent(Wallpapers.current + frame.modelData)
                }
            }
        }
    }
}
