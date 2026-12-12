pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Widgets

import qs.island
import qs.services
import qs.theme
import qs.widgets

// Normal bar: three zones of parts (bar.left, bar.center, bar.right: the
// workspace dots, the clock, the battery, the tray) over the synth. The state
// icons live in the dock under it. The centre is also the caption slot
// (Caption): a hovered dot, clock, battery, tray item or dock icon names
// itself there in place of the centre zone.
IslandView {
    id: root

    required property string output

    // The parts by their names in the settings
    readonly property var parts: ({
            workspaces: workspacesPart,
            clock: clockPart,
            battery: batteryPart,
            tray: trayPart
        })

    // The centre zone stays centred, so the wider side sets the width on both sides
    implicitWidth: Math.max(Theme.barMinWidth, Math.max(Theme.clockWidth, centerZone.implicitWidth) + 2 * (Math.max(leftZone.implicitWidth, rightZone.implicitWidth) + Theme.barPadding))
    implicitHeight: Theme.barHeight
    radius: Theme.barRadius

    // A caption shows in the centre (bar.caption)
    readonly property bool captioned: Caption.active

    // "Workspace 3": the number a compositor names it by (Hyprland's default
    // names), else its place among the dots; a named workspace's name comes
    // as the detail
    function workspaceName(ws: var, index: int): string {
        const name = ws.name ?? "";
        return "Workspace " + (/^\d+$/.test(name) ? name : index + 1);
    }
    function workspaceDetail(ws: var): string {
        const name = ws.name ?? "";
        return /^\d+$/.test(name) ? "" : name;
    }

    // "3 h 10 min", "40 min", "2 h"
    function duration(seconds: real): string {
        const total = Math.max(1, Math.round(seconds / 60));
        const h = Math.floor(total / 60);
        const m = total % 60;
        return h === 0 ? `${m} min` : m === 0 ? `${h} h` : `${h} h ${m} min`;
    }

    // The battery's caption: the level and UPower's estimate; without one
    // (UPower reports 0) only the level, "on AC" when plugged in
    function batteryFact(level: real, charging: bool, toEmpty: real, toFull: real): string {
        const percent = Math.round(level * 100) + "%";
        if (charging)
            return toFull > 0 ? "Charging, full in " + duration(toFull) : percent + ", on AC";
        return toEmpty > 0 ? percent + ", " + duration(toEmpty) + " left" : percent;
    }

    // A loaded part that has something to show (`shown`); a battery without
    // a battery, dots without workspaces and an empty tray take no room.
    // Takes var: the parts' own `shown` is unknown to the linter on Item.
    function shown(part: var): bool {
        return part !== null && part.shown;
    }

    // One zone: its parts in a row, in the order of the settings
    component Zone: Row {
        id: zone

        required property var names

        anchors.verticalCenter: parent.verticalCenter

        Repeater {
            model: zone.names

            Loader {
                required property string modelData

                anchors.verticalCenter: parent.verticalCenter
                sourceComponent: root.parts[modelData]
                visible: root.shown(item)
            }
        }
    }

    // The bar itself takes no clicks (owner): only the workspace dots and
    // the tray icons do
    Synth {
        // All the free space between the left and right zones
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.left: leftZone.right
        anchors.right: rightZone.left
        anchors.leftMargin: Theme.barGroupGap
        anchors.rightMargin: Theme.barGroupGap
        // Off: hidden, and cava doesn't run
        visible: Settings.bar.synth
        running: root.active && Settings.bar.synth
    }

    // Centred on the bar, whatever sits left and right of it. Under a
    // caption it fades out but keeps its width, so the bar never resizes on
    // hover.
    Zone {
        id: centerZone

        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Theme.barGroupGap
        names: Settings.bar.center
        opacity: root.captioned ? 0 : 1

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.captionFade
                easing.type: Easing.Linear
            }
        }
    }

    Zone {
        id: leftZone

        anchors.left: parent.left
        anchors.leftMargin: Theme.barPadding
        spacing: 14
        names: Settings.bar.left
    }

    Zone {
        id: rightZone

        anchors.right: parent.right
        anchors.rightMargin: Theme.barPadding
        spacing: 10
        names: Settings.bar.right
    }

    // The caption slot: icon, name (ink) and " · detail" (dim) at the bar's
    // font size, centred in the room between the side zones and elided to
    // it (the detail first, then the name)
    Item {
        id: caption

        readonly property real room: Math.max(0, root.width - 2 * (Math.max(leftZone.implicitWidth, rightZone.implicitWidth) + Theme.barPadding + Theme.barGroupGap))
        // Tray icons are images; everything else is an Icons path
        readonly property bool image: /^(image|file|qrc|https?):|^\//.test(Caption.icon)
        readonly property real iconRoom: Caption.icon === "" ? 0 : 16 + 6

        anchors.centerIn: parent
        width: room
        height: parent.height
        opacity: root.captioned ? 1 : 0
        visible: opacity > 0

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.captionFade
                easing.type: Easing.Linear
            }
        }

        Binding {
            target: Caption
            property: "contentWidth"
            value: captionRow.width
        }

        Row {
            id: captionRow

            anchors.centerIn: parent

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                visible: Caption.icon !== "" && !caption.image
                path: caption.image ? "" : Caption.icon
            }

            IconImage {
                anchors.verticalCenter: parent.verticalCenter
                visible: Caption.icon !== "" && caption.image
                implicitSize: 16
                source: caption.image ? Caption.icon : ""
                asynchronous: true
            }

            Item {
                visible: Caption.icon !== ""
                width: 6
                height: 1
            }

            Label {
                id: captionName

                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(Math.ceil(implicitWidth), caption.room - caption.iconRoom)
                // App titles, tooltips and workspace names come from outside:
                // never render them as markup
                textFormat: Text.PlainText
                text: Caption.name
            }

            Label {
                anchors.verticalCenter: parent.verticalCenter
                visible: Caption.detail !== "" && width > 0
                width: Math.max(0, Math.min(Math.ceil(implicitWidth), caption.room - caption.iconRoom - captionName.width))
                textFormat: Text.PlainText
                text: " · " + Caption.detail
                color: Theme.inkDim
            }
        }
    }

    Component {
        id: workspacesPart

        WorkspaceDots {
            id: dots

            readonly property bool shown: count > 0

            output: root.output
            interactive: true
            activeWidth: Theme.dotActiveWidth

            // The caption names the dot nearest the pointer
            HoverHandler {
                id: dotsHover

                margin: 6
            }

            CaptionSource {
                readonly property int index: dotsHover.hovered ? dots.indexAt(dotsHover.point.position.x) : -1
                readonly property var workspace: index >= 0 ? dots.workspaces[index] ?? null : null

                hovered: workspace !== null
                name: workspace ? root.workspaceName(workspace, index) : ""
                detail: workspace ? root.workspaceDetail(workspace) : ""
            }
        }
    }

    Component {
        id: clockPart

        Label {
            readonly property bool shown: true

            text: Clock.bar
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

    // Only with a laptop battery: a green bolt on AC, a red warning below
    // battery.low on battery, else a battery with three, two or one bars by
    // its level
    Component {
        id: batteryPart

        Row {
            id: battery

            readonly property bool shown: Power.hasBattery
            readonly property color tint: Power.batteryLow ? Theme.bad : Power.charging ? Theme.good : Theme.inkDim
            readonly property string glyph: Power.charging ? Icons.zap : Power.batteryLow ? Icons.batteryWarning : Power.batteryLevel > 2 / 3 ? Icons.batteryFull : Power.batteryLevel > 1 / 3 ? Icons.batteryMedium : Icons.batteryLow

            spacing: 4

            HoverHandler {
                id: batteryHover
            }

            CaptionSource {
                hovered: batteryHover.hovered
                icon: battery.glyph
                name: "Battery"
                detail: root.batteryFact(Power.batteryLevel, Power.charging, Power.timeToEmpty, Power.timeToFull)
            }

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                path: battery.glyph
                color: battery.tint
            }

            Label {
                anchors.verticalCenter: parent.verticalCenter
                text: Math.round(Power.batteryLevel * 100) + "%"
                color: battery.tint
                font.pixelSize: Theme.smallFontSize
            }
        }
    }

    // The tray icons, 10 apart like the right zone's parts
    Component {
        id: trayPart

        Row {
            readonly property bool shown: icons.count > 0

            spacing: 10

            Repeater {
                id: icons

                model: Tray.shown

                TrayItem {
                    required property var modelData
                    item: modelData
                }
            }
        }
    }
}
