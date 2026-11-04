import QtQuick
import QtQuick.Layouts

import qs.island
import qs.services
import qs.theme
import qs.widgets

// Media: now playing.
PanelView {
    RowLayout {
        Layout.fillWidth: true
        spacing: 14

        Rectangle {
            implicitWidth: 64
            implicitHeight: 64
            radius: 10
            gradient: Gradient {
                GradientStop {
                    position: 0
                    color: "#3b2a4a"
                }
                GradientStop {
                    position: 1
                    color: "#d9734a"
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 6

            Label {
                Layout.fillWidth: true
                text: Media.title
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

            Label {
                text: "◀"
                color: Theme.textDim
                TapHandler {
                    onTapped: Media.previous()
                }
            }
            Label {
                text: Media.playing ? "❚❚" : "▶"
                font.pixelSize: 15
                TapHandler {
                    onTapped: Media.togglePlaying()
                }
            }
            Label {
                text: "▶"
                color: Theme.textDim
                TapHandler {
                    onTapped: Media.next()
                }
            }
        }
    }
}
