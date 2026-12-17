import QtQuick

import qs.island
import qs.services
import qs.widgets

// The clock (clock.bar); the caption gives the long date and the week.
BarPart {
    id: root

    implicitWidth: clock.implicitWidth
    implicitHeight: clock.implicitHeight

    Label {
        id: clock

        text: Clock.bar
        tabular: true
        font.weight: Font.DemiBold

        HoverHandler {
            id: clockHover
        }

        CaptionSource {
            hovered: clockHover.hovered
            name: Clock.longDate
            detail: "week " + Clock.week
        }
    }
}
