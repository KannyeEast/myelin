import QtQuick

import qs.theme

// The island's text: fonts.ui at the body size in ink. `mono`: code, a
// command or keys, in fonts.mono. `tabular`: a number that changes (a clock,
// a percentage, a count, a time), with every digit as wide as the others
// (OpenType tnum), so the text doesn't jitter or shift as it counts.
Text {
    property bool mono: false
    property bool tabular: false

    color: Theme.ink
    elide: Text.ElideRight
    font.family: mono ? Theme.monoFont : Theme.font
    font.pixelSize: Theme.fontSize
    font.features: tabular ? Theme.tabularDigits : ({})
}
