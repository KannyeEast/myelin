import QtQuick

import qs.island
import qs.lib
import qs.services
import qs.theme
import qs.widgets

// With a battery (bar.battery, Battery.hasBattery): a green bolt on AC, a
// red warning below battery.low on battery, else a battery with three,
// two or one bars by its level. A click opens Power (while the power
// module is on).
BarPart {
    id: root

    readonly property color tint: Battery.batteryLow ? Theme.bad : Battery.charging ? Theme.good : Theme.inkDim
    readonly property string glyph: Battery.charging ? Icons.zap : Battery.batteryLow ? Icons.batteryWarning : Battery.batteryLevel > 2 / 3 ? Icons.batteryFull : Battery.batteryLevel > 1 / 3 ? Icons.batteryMedium : Icons.batteryLow

    // The battery's caption: the level and UPower's estimate; without one
    // (UPower reports 0) only the level, "on AC" when plugged in
    function fact(level: real, charging: bool, toEmpty: real, toFull: real): string {
        const percent = Format.percent(level);
        if (charging)
            return toFull > 0 ? "Charging, full in " + Format.duration(toFull) : percent + ", on AC";
        return toEmpty > 0 ? percent + ", " + Format.duration(toEmpty) + " left" : percent;
    }

    shown: Battery.hasBattery
    implicitWidth: battery.implicitWidth
    implicitHeight: battery.implicitHeight

    Row {
        id: battery

        spacing: Theme.gapSmall

        HoverHandler {
            id: batteryHover
        }

        TapHandler {
            enabled: IslandState.enabled("power")
            onTapped: IslandState.togglePanel("power")
        }

        CaptionSource {
            hovered: batteryHover.hovered
            icon: root.glyph
            name: "Battery"
            detail: root.fact(Battery.batteryLevel, Battery.charging, Battery.timeToEmpty, Battery.timeToFull)
        }

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            path: root.glyph
            color: root.tint
        }

        Label {
            anchors.verticalCenter: parent.verticalCenter
            text: Format.percent(Battery.batteryLevel)
            color: root.tint
            tabular: true
            font.pixelSize: Theme.smallFontSize
        }
    }
}
