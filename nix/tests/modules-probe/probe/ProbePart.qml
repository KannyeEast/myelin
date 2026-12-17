import QtQuick

import qs.island.bar
import qs.services

// The probe's bar part (the flake check modules-probe): its key's text
BarPart {
    implicitWidth: label.implicitWidth
    implicitHeight: label.implicitHeight

    Text {
        id: label

        text: Settings.valueAt("probe.answer")
    }
}
