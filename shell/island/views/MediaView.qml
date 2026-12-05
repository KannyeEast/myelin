import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets

import qs.island
import qs.services
import qs.theme
import qs.widgets

// Media: now playing.
PanelView {
    RowLayout {
        Layout.fillWidth: true
        spacing: 14

        // Cover art; a plain tile while there is none or it is still loading
        ClippingRectangle {
            implicitWidth: 64
            implicitHeight: 64
            radius: 10
            color: Theme.rowHover

            Image {
                anchors.fill: parent
                source: Media.artUrl
                fillMode: Image.PreserveAspectCrop
                sourceSize.width: 128
                sourceSize.height: 128
                asynchronous: true
                visible: status === Image.Ready
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 6

            Label {
                Layout.fillWidth: true
                text: Media.available ? Media.title : "Nothing playing"
                font.pixelSize: 13
                font.weight: Font.DemiBold
            }

            Label {
                Layout.fillWidth: true
                text: Media.artist
                color: Theme.textDim
                font.pixelSize: Theme.smallFontSize
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 3
                radius: 2
                color: Theme.hairline

                Rectangle {
                    width: parent.width * Media.position
                    height: parent.height
                    radius: 2
                    color: Theme.accent
                }
            }
        }

        RowLayout {
            spacing: 12

            Icon {
                path: "M12 3.5v9L5.5 8z M4 3.5v9"
                TapHandler {
                    onTapped: Media.previous()
                }
            }
            Icon {
                // Both centred on x = 8, so the toggle does not shift
                path: Media.playing ? "M5.5 3.5v9 M10.5 3.5v9" : "M4.5 3v10l7-5z"
                color: Theme.text
                strokeWidth: 1.8
                TapHandler {
                    onTapped: Media.togglePlaying()
                }
            }
            Icon {
                path: "M4 3.5v9L10.5 8z M12 3.5v9"
                TapHandler {
                    onTapped: Media.next()
                }
            }
        }
    }
}
