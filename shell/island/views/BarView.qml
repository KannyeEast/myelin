pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Widgets

import qs.island
import qs.lib
import qs.services
import qs.theme
import qs.widgets

// Normal bar: three zones of parts (bar.left, bar.center, bar.right: the
// workspace dots, the clock, the keyboard layout, the tray, the battery)
// over the synth. While an app records from the microphone (Bus.micShown:
// the sound module, sound.mic) the tray that folds draws a mic glyph before
// its icons, also with no tray items. The state icons live in the dock
// under it. The centre is also the caption slot (Caption): a hovered dot,
// clock, keyboard layout, battery, mic glyph, tray item, `+n` or dock icon
// names itself there in place of the centre zone, and so does a media title
// cut short (without full island.motion).
//
// The bar stays within Theme.barMaxWidth by folding the tray: the first tray
// part draws only as many icons as its zone has room for after the mic
// glyph (and at most bar.tray.max), the rest go behind a +n chip that opens
// the tray list (TrayView, through Tray.barCount). Only the tray folds:
// other parts too wide for the limit still widen the bar.
//
// Input: a workspace dot focuses its workspace, the wheel anywhere over the
// zone holding the dots steps to the previous or next one; the keyboard
// layout switches to the next one on a click, the next or previous one on
// the wheel; tray icons take their own clicks and wheel (TrayItem); +n opens
// the tray list; the mic glyph opens Sound; the battery opens Power. The
// rest of the bar takes no clicks.
IslandView {
    id: root

    required property string output

    // The parts by their names in the settings
    readonly property var parts: ({
            workspaces: workspacesPart,
            clock: clockPart,
            layout: layoutPart,
            tray: trayPart,
            battery: batteryPart
        })
    // Parts that show a status (the battery): a 1 x 14 divider parts each
    // from a neighbour in its zone that is no status part
    readonly property var statusParts: ["battery"]

    // The tray part that folds: the first "tray" of the left, centre and
    // right zones, in that order ("" and -1 without one)
    readonly property string foldZone: Settings.bar.left.includes("tray") ? "left" : Settings.bar.center.includes("tray") ? "center" : Settings.bar.right.includes("tray") ? "right" : ""
    readonly property int foldIndex: foldZone === "" ? -1 : Settings.bar[foldZone].indexOf("tray")
    // How many tray icons it draws; the tray list shows the others
    readonly property int trayCount: foldZone === "left" ? leftZone.trayCount : foldZone === "center" ? centerZone.trayCount : foldZone === "right" ? rightZone.trayCount : 0
    // The widest the +n chip gets: its text with as many digits as the tray
    // has items (tabular digits: every count with that many digits is as
    // wide)
    readonly property real chipReserve: Math.ceil(chipMetrics.advanceWidth) + 2 * Theme.pillPadding
    // One tray icon and the gap after it
    readonly property real trayStep: Theme.trayIconSize + Theme.traySpacing
    // The room the mic glyph takes from the folding tray's icons while it
    // shows: one icon step
    readonly property real micStep: Bus.micShown ? trayStep : 0

    Binding {
        target: Tray
        property: "barCount"
        value: root.trayCount
    }

    TextMetrics {
        id: chipMetrics

        font.family: Theme.font
        font.pixelSize: Theme.tinyFontSize
        font.features: Theme.tabularDigits
        text: "+" + Tray.shown.length
    }

    // How many of `total` tray icons fit in `room` px (Theme.trayIconSize,
    // Theme.traySpacing apart), at most `max` (0: no limit). When not all
    // of them can show, the +n chip's room is kept after the ones that do.
    function fitCount(total: int, room: real, max: int): int {
        const step = trayStep;
        if (total * step - Theme.traySpacing <= room && (max === 0 || total <= max))
            return total;
        const fit = Math.max(0, Math.floor((room - chipReserve) / step));
        return Math.min(total, fit, max > 0 ? max : total);
    }

    // Up: the previous workspace, down: the next
    function scrolled(event: WheelEvent): void {
        const step = workspaceNotches.step(event);
        if (step !== 0)
            stepWorkspace(step);
    }

    // Up: the previous keyboard layout, down: the next
    function layoutScrolled(event: WheelEvent): void {
        const step = layoutNotches.step(event);
        if (step !== 0)
            Compositor.switchLayout(step);
    }

    // Focuses the workspace before (-1) or after (1) the active one among
    // this output's dots; nothing past either end
    function stepWorkspace(step: int): void {
        const all = Compositor.workspacesOn(output);
        const i = all.findIndex(ws => ws.active);
        const j = i + step;
        if (i >= 0 && j >= 0 && j < all.length)
            Compositor.focusWorkspace(all[j].id);
    }

    WheelSteps {
        id: workspaceNotches

        interval: Theme.workspaceScrollGap
    }

    WheelSteps {
        id: layoutNotches

        interval: Theme.layoutScrollGap
    }

    // The centre zone stays centred, so the wider side sets the width on both sides
    implicitWidth: Math.max(Theme.barMinWidth, Math.max(Theme.clockWidth, centerZone.implicitWidth) + 2 * (Math.max(leftZone.implicitWidth, rightZone.implicitWidth) + Theme.barPadding))
    implicitHeight: Theme.barHeight
    radius: Theme.barRadius

    // A caption shows in the centre (bar.caption)
    readonly property bool captioned: Caption.active

    // "Workspace 3": the number a compositor names it by (Hyprland's default
    // names), else its place among the output's workspaces (also counting
    // ones workspaces.empty hides); the detail is a named
    // workspace's name and its windows: "2 windows", "1 window", "empty"
    function workspaceName(ws: var, index: int): string {
        const name = ws.name ?? "";
        return "Workspace " + (/^\d+$/.test(name) ? name : (ws.place ?? index + 1));
    }
    function workspaceDetail(ws: var, windows: int): string {
        const name = ws.name ?? "";
        const count = windows === 0 ? "empty" : windows === 1 ? "1 window" : windows + " windows";
        return /^\d+$/.test(name) || name === "" ? count : name + " · " + count;
    }

    // The battery's caption: the level and UPower's estimate; without one
    // (UPower reports 0) only the level, "on AC" when plugged in
    function batteryFact(level: real, charging: bool, toEmpty: real, toFull: real): string {
        const percent = Format.percent(level);
        if (charging)
            return toFull > 0 ? "Charging, full in " + Format.duration(toFull) : percent + ", on AC";
        return toEmpty > 0 ? percent + ", " + Format.duration(toEmpty) + " left" : percent;
    }

    // A loaded part that has something to show (`shown`); a battery without
    // a battery, dots without workspaces and an empty tray take no room.
    // Takes var: the parts' own `shown` is unknown to the linter on Item.
    function shown(part: var): bool {
        return part !== null && part.shown;
    }

    // One zone: its parts in a row, in the order of the settings, as tall as
    // the bar. `budget`: the widest its parts may get before the bar would
    // pass barMaxWidth, read only by the zone holding the tray that folds
    // (foldAt, its index there; -1 elsewhere).
    component Zone: Item {
        id: zone

        required property var names
        property real spacing: 0
        property real budget: 0
        property int foldAt: -1

        // The slots in order, kept as the Repeater adds and removes them
        // (bindings reading itemAt() miss slots that come later)
        property var slotList: []

        // The room the folding tray has: the budget less the other shown
        // parts, the spacings and its own divider. Never reads its own
        // slot's width or the zone's (a binding loop).
        readonly property real trayRoom: {
            if (foldAt < 0)
                return 0;
            let others = 0;
            let n = 1;
            for (let i = 0; i < slotList.length; i++) {
                const slot = slotList[i] as Slot;
                if (!slot || i === foldAt)
                    continue;
                if (slot.shown) {
                    n++;
                    others += slot.implicitWidth;
                }
            }
            const own = slotList[foldAt] as Slot;
            const divider = own && own.divided ? 1 + spacing : 0;
            return budget - others - spacing * (n - 1) - divider;
        }
        readonly property int trayCount: foldAt < 0 ? 0 : root.fitCount(Tray.shown.length, trayRoom - root.micStep, Settings.bar.tray.max)

        // A divider goes before the shown slot at `index` when the shown
        // slot before it is a status part and it isn't, or the other way
        function dividedAt(index: int): bool {
            const here = slotList[index] as Slot;
            for (let i = index - 1; here && i >= 0; i--) {
                const before = slotList[i] as Slot;
                if (before && before.shown)
                    return before.status !== here.status;
            }
            return false;
        }

        anchors.top: parent.top
        anchors.bottom: parent.bottom
        implicitWidth: row.implicitWidth

        Row {
            id: row

            anchors.verticalCenter: parent.verticalCenter
            spacing: zone.spacing

            Repeater {
                id: slots

                model: zone.names
                onItemAdded: (index, item) => {
                    const all = zone.slotList.slice();
                    all.splice(index, 0, item);
                    zone.slotList = all;
                }
                onItemRemoved: (index, item) => zone.slotList = zone.slotList.filter(s => s !== item)

                Slot {
                    owner: zone
                }
            }
        }

        // Anywhere over the zone holding the dots: the previous or next
        // workspace. The vertical wheel only.
        WheelHandler {
            target: null
            enabled: zone.names.includes("workspaces")
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => root.scrolled(event)
        }
    }

    // One part of a zone, after its divider when it has one. The first tray
    // of the bar (the zone's foldAt) draws the mic glyph and only the zone's
    // trayCount icons.
    component Slot: Row {
        id: slot

        required property string modelData
        required property int index
        // The zone it is in
        required property Zone owner

        readonly property bool shown: root.shown(part.item)
        readonly property bool status: root.statusParts.includes(modelData)
        readonly property bool divided: shown && owner.dividedAt(index)
        // Also checks the name: while the settings change, foldAt may point
        // at a slot that is about to go
        readonly property bool folds: owner.foldAt === index && modelData === "tray"

        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        spacing: owner.spacing
        visible: shown

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            visible: slot.divided
            width: 1
            height: Theme.statusDividerHeight
            color: Theme.divider
        }

        Loader {
            id: part

            anchors.verticalCenter: parent.verticalCenter
            sourceComponent: root.parts[slot.modelData]
        }

        // Only the folding tray has `limit`: no target elsewhere
        Binding {
            target: slot.folds ? part.item : null
            property: "limit"
            value: slot.owner.trayCount
        }
    }

    // The bar's free space takes no clicks: only its parts do (see above)
    Synth {
        // Over the whole bar, masked to the free space between the side
        // zones and the centre: the caption while one shows, else the centre
        // zone, at their drawn widths
        anchors.fill: parent
        leftEnd: leftZone.x + leftZone.width
        rightStart: rightZone.x
        centreHalf: (root.captioned ? Caption.contentWidth : centerZone.width) / 2
        // Off (bar.synth false, the bar closed, island.motion not "full",
        // the media module off: it draws what plays): nothing drawn, and
        // cava doesn't run
        running: root.active && Settings.bar.synth && Theme.motion === "full" && Settings.moduleOn("media")
    }

    // Centred on the bar, whatever sits left and right of it. Under a
    // caption it fades out but keeps its width, so the bar never resizes on
    // hover.
    Zone {
        id: centerZone

        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Theme.barGroupGap
        names: Settings.bar.center
        foldAt: root.foldZone === "center" ? root.foldIndex : -1
        // The bar is as wide as the centre plus both sides at the wider one
        budget: root.foldZone === "center" ? Theme.barMaxWidth - 2 * (Math.max(leftZone.implicitWidth, rightZone.implicitWidth) + Theme.barPadding) : 0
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
        spacing: Theme.barLeftSpacing
        names: Settings.bar.left
        foldAt: root.foldZone === "left" ? root.foldIndex : -1
        budget: root.foldZone === "left" ? root.sideBudget : 0
    }

    Zone {
        id: rightZone

        anchors.right: parent.right
        anchors.rightMargin: Theme.barPadding
        spacing: Theme.barRightSpacing
        names: Settings.bar.right
        foldAt: root.foldZone === "right" ? root.foldIndex : -1
        budget: root.foldZone === "right" ? root.sideBudget : 0
    }

    // A side zone's room: both sides are as wide as the wider one, around
    // the centre (at least clockWidth)
    readonly property real sideBudget: (Theme.barMaxWidth - Math.max(Theme.clockWidth, centerZone.implicitWidth)) / 2 - Theme.barPadding

    // The caption slot: icon, name (ink) and " · detail" (dim) at the bar's
    // font size, centred in the room between the side zones and elided to
    // it (the detail first, then the name)
    Item {
        id: caption

        readonly property real room: Math.max(0, root.width - 2 * (Math.max(leftZone.implicitWidth, rightZone.implicitWidth) + Theme.barPadding + Theme.barGroupGap))
        // Tray icons are images; everything else is an Icons path
        readonly property bool image: /^(image|file|qrc|https?):|^\//.test(Caption.icon)
        readonly property real iconRoom: Caption.icon === "" ? 0 : Theme.iconSize + Theme.gap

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
                implicitSize: Theme.iconSize
                source: caption.image ? Caption.icon : ""
                asynchronous: true
            }

            Item {
                visible: Caption.icon !== ""
                width: Theme.gap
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
            activeWidth: Theme.barDotActiveWidth

            // The caption names the dot nearest the pointer
            HoverHandler {
                id: dotsHover

                margin: Theme.dotHitMargin
            }

            CaptionSource {
                readonly property int index: dotsHover.hovered ? dots.indexAt(dotsHover.point.position.x) : -1
                readonly property var workspace: index >= 0 ? dots.workspaces[index] ?? null : null

                hovered: workspace !== null
                name: workspace ? root.workspaceName(workspace, index) : ""
                detail: workspace ? root.workspaceDetail(workspace, Compositor.windowCount(workspace.id)) : ""
            }
        }
    }

    Component {
        id: clockPart

        Label {
            readonly property bool shown: true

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

    // The keyboard layout's short name ("EN"), with more than one layout
    // (bar.layout "auto"). A click: the next layout; the wheel: the next or
    // previous one.
    Component {
        id: layoutPart

        Label {
            id: layout

            readonly property bool shown: Settings.bar.layout === "auto" && Compositor.layoutCount > 1

            text: Compositor.layoutShort
            color: layoutHover.hovered ? Theme.ink : Theme.inkDim
            font.pixelSize: Theme.smallFontSize
            font.weight: Font.DemiBold

            HoverHandler {
                id: layoutHover

                margin: Theme.hitMargin
            }

            TapHandler {
                margin: Theme.hitMargin
                onTapped: Compositor.switchLayout(1)
            }

            WheelHandler {
                target: null
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: event => root.layoutScrolled(event)
            }

            CaptionSource {
                hovered: layoutHover.hovered
                icon: Icons.keyboard
                name: "Keyboard layout"
                detail: Compositor.layoutName
            }
        }
    }

    // With a battery (bar.battery, Battery.hasBattery): a green bolt on AC, a
    // red warning below battery.low on battery, else a battery with three,
    // two or one bars by its level. A click opens Power (while the power
    // module is on).
    Component {
        id: batteryPart

        Row {
            id: battery

            readonly property bool shown: Battery.hasBattery
            readonly property color tint: Battery.batteryLow ? Theme.bad : Battery.charging ? Theme.good : Theme.inkDim
            readonly property string glyph: Battery.charging ? Icons.zap : Battery.batteryLow ? Icons.batteryWarning : Battery.batteryLevel > 2 / 3 ? Icons.batteryFull : Battery.batteryLevel > 1 / 3 ? Icons.batteryMedium : Icons.batteryLow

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
                icon: battery.glyph
                name: "Battery"
                detail: root.batteryFact(Battery.batteryLevel, Battery.charging, Battery.timeToEmpty, Battery.timeToFull)
            }

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                path: battery.glyph
                color: battery.tint
            }

            Label {
                anchors.verticalCenter: parent.verticalCenter
                text: Format.percent(Battery.batteryLevel)
                color: battery.tint
                tabular: true
                font.pixelSize: Theme.smallFontSize
            }
        }
    }

    // The tray icons, traySpacing apart. The tray that folds (Slot sets
    // `limit`) draws the mic glyph while an app records (Bus.micShown), the
    // first `limit` icons and a +n chip for the others; any other tray part
    // draws the icons only, all of them. The icons stay in one Repeater over
    // Tray.shown (only hidden past the limit): a new model would rebuild
    // them and close an open menu.
    Component {
        id: trayPart

        Row {
            id: tray

            // -1: no limit
            property int limit: -1
            readonly property int count: limit < 0 ? icons.count : Math.min(limit, icons.count)
            readonly property bool mic: limit >= 0 && Bus.micShown
            readonly property bool shown: icons.count > 0 || mic

            spacing: Theme.traySpacing

            // The microphone in use, in the tray's colour (bar.tray.tint); a
            // click opens Sound (while the sound module is on)
            Icon {
                anchors.verticalCenter: parent.verticalCenter
                visible: tray.mic
                implicitWidth: Theme.trayIconSize
                implicitHeight: Theme.trayIconSize
                path: Icons.mic
                color: Theme.trayTint

                HoverHandler {
                    id: micHover

                    margin: Theme.hitMargin
                }

                TapHandler {
                    margin: Theme.hitMargin
                    enabled: IslandState.enabled("sound")
                    onTapped: IslandState.togglePanel("sound")
                }

                CaptionSource {
                    hovered: micHover.hovered
                    icon: Icons.mic
                    name: "Microphone"
                    detail: Format.inUseBy(Bus.micApps)
                }
            }

            Repeater {
                id: icons

                model: Tray.shown

                TrayItem {
                    required property var modelData
                    required property int index

                    item: modelData
                    visible: index < tray.count
                }
            }

            // The others: opens the tray list; an accent dot under it while
            // one of them asks for attention
            Pill {
                id: chip

                readonly property int more: icons.count - tray.count

                anchors.verticalCenter: parent.verticalCenter
                visible: more > 0
                text: "+" + chip.more
                lit: chipHover.hovered

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.bottom
                    anchors.topMargin: 1
                    visible: Tray.shown.slice(tray.count).some(i => Tray.needsAttention(i))
                    width: Theme.attentionDot
                    height: width
                    radius: width / 2
                    color: Theme.accentInk
                }

                HoverHandler {
                    id: chipHover
                }

                TapHandler {
                    onTapped: IslandState.togglePanel("tray")
                }

                CaptionSource {
                    hovered: chipHover.hovered
                    name: chip.more + " more"
                }
            }
        }
    }
}
