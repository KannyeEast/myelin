import QtQuick
import QtQuick.Layouts

import qs.island
import qs.services
import qs.widgets

// Sound: volume and brightness sliders.
PanelView {
    LevelSlider {
        Layout.leftMargin: 6
        Layout.rightMargin: 6
        label: "Volume"
        value: Audio.volume
        onMoved: value => Audio.setVolume(value)
    }

    LevelSlider {
        Layout.leftMargin: 6
        Layout.rightMargin: 6
        label: "Brightness"
        value: Brightness.level
        onMoved: value => Brightness.setLevel(value)
    }
}
