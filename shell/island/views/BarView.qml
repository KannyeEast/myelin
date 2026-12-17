pragma ComponentBehavior: Bound

import QtQuick

import qs.generated
import qs.island
import qs.island.bar
import qs.lib
import qs.registry
import qs.services
import qs.theme
import qs.widgets

// Normal bar: three zones of parts (bar.left, bar.center, bar.right: the
// workspace dots, the clock, the keyboard layout, the tray, the battery;
// registry/BarParts.qml, one file each in island/bar/; and the modules'
// parts, generated/PartViews.qml) over the synth. The
// state icons live in the dock under it. The centre is also the caption slot
// (Caption, BarCaption): a hovered dot, clock, keyboard layout, battery, mic
// glyph, tray item, `+n` or dock icon names itself there in place of the
// centre zone, and so does a media title cut short (without full
// island.motion).
//
// The bar stays within Theme.barMaxWidth by folding the part that folds
// (BarParts.folding: the tray, TrayPart): the first one of the left, centre
// and right zones gets the room its zone has left (Zone.foldRoom) and draws
// only what fits there, the rest behind a +n chip; how many it draws goes to
// IslandState.barFoldCount. Only that part folds: other parts too wide for
// the limit still widen the bar.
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

    // The parts by their names in the settings: the core's, else a
    // module's (null while its module is off: its slot takes no room)
    readonly property var parts: Object.assign({}, moduleParts.parts, {
        workspaces: workspacesPart,
        clock: clockPart,
        layout: layoutPart,
        tray: trayPart,
        battery: batteryPart
    })

    PartViews {
        id: moduleParts
    }

    // The zone holding the part that folds: the first of the left, centre
    // and right zones that names it ("" and -1 without one)
    readonly property string foldZone: BarParts.folding === "" ? "" : Settings.bar.left.includes(BarParts.folding) ? "left" : Settings.bar.center.includes(BarParts.folding) ? "center" : Settings.bar.right.includes(BarParts.folding) ? "right" : ""
    readonly property int foldIndex: foldZone === "" ? -1 : Settings.bar[foldZone].indexOf(BarParts.folding)

    Binding {
        target: IslandState
        property: "barFoldCount"
        value: root.foldZone === "left" ? leftZone.foldCount : root.foldZone === "center" ? centerZone.foldCount : root.foldZone === "right" ? rightZone.foldCount : 0
    }

    // Up: the previous workspace, down: the next
    function scrolled(event: WheelEvent): void {
        const step = workspaceNotches.step(event);
        if (step !== 0)
            stepWorkspace(step);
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

    // The centre zone stays centred, so the wider side sets the width on both sides
    implicitWidth: Math.max(Theme.barMinWidth, Math.max(Theme.clockWidth, centerZone.implicitWidth) + 2 * (Math.max(leftZone.implicitWidth, rightZone.implicitWidth) + Theme.barPadding))
    implicitHeight: Theme.barHeight
    radius: Theme.barRadius

    // A caption shows in the centre (bar.caption)
    readonly property bool captioned: Caption.active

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
        parts: root.parts
        foldAt: root.foldZone === "center" ? root.foldIndex : -1
        // The bar is as wide as the centre plus both sides at the wider one
        budget: root.foldZone === "center" ? Theme.barMaxWidth - 2 * (Math.max(leftZone.implicitWidth, rightZone.implicitWidth) + Theme.barPadding) : 0
        opacity: root.captioned ? 0 : 1
        onScrolled: event => root.scrolled(event)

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
        parts: root.parts
        foldAt: root.foldZone === "left" ? root.foldIndex : -1
        budget: root.foldZone === "left" ? root.sideBudget : 0
        onScrolled: event => root.scrolled(event)
    }

    Zone {
        id: rightZone

        anchors.right: parent.right
        anchors.rightMargin: Theme.barPadding
        spacing: Theme.barRightSpacing
        names: Settings.bar.right
        parts: root.parts
        foldAt: root.foldZone === "right" ? root.foldIndex : -1
        budget: root.foldZone === "right" ? root.sideBudget : 0
        onScrolled: event => root.scrolled(event)
    }

    // A side zone's room: both sides are as wide as the wider one, around
    // the centre (at least clockWidth)
    readonly property real sideBudget: (Theme.barMaxWidth - Math.max(Theme.clockWidth, centerZone.implicitWidth)) / 2 - Theme.barPadding

    // Centred in the room between the side zones
    BarCaption {
        anchors.centerIn: parent
        height: parent.height
        room: Math.max(0, root.width - 2 * (Math.max(leftZone.implicitWidth, rightZone.implicitWidth) + Theme.barPadding + Theme.barGroupGap))
        shown: root.captioned
    }

    Component {
        id: workspacesPart

        WorkspacesPart {
            output: root.output
        }
    }

    Component {
        id: clockPart

        ClockPart {}
    }

    Component {
        id: layoutPart

        LayoutPart {}
    }

    Component {
        id: batteryPart

        BatteryPart {}
    }

    Component {
        id: trayPart

        TrayPart {}
    }
}
