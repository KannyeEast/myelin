import QtQuick

import qs.generated
import qs.registry
import qs.theme
import qs.island.views

// The morphing island. The header is the Rest notch, a peek or the bar: it
// takes size, position and corner radius from its view and animates towards
// them. Under the bar hangs the dock as a lip of its outline; the dock never
// moves, and states with more to show open their panel below it, in the
// lip's sunken frame. IslandShape draws all of it as one outline from the
// animated numbers here. Views cross-fade inside the header and the panel.
// Peeks have two views (IslandState.peekSlot): a peek taking another's place
// comes in on the other one while the old content fades out.
//
// Motion (design v2 "Motion"): every number of the shape has a Behavior, so
// a change retargets from wherever the shape is, never restarts. Their
// duration and curve come from IslandState.motion (open, close, switch,
// peek, swap, resize), which IslandState.go() sets before it changes the
// mode; a swap takes the resize timing (the shape doesn't move). A
// Behavior reads its duration when its target moves, before bindings on the
// same change update: never bind a duration to the mode, the header or the
// panel here, only to IslandState.motion.
//
// The panel views: the core's, static instances here, and the modules'
// panels (generated/Panels.qml), each found by its registry id (viewId).
// IslandState reads this island through IslandState.body (a view's
// `docked`).
//
// The root is the island's focus scope: it holds the keyboard focus whenever
// no text field does (also after a focused field hides), and Escape that no
// field took closes the island. Ctrl+Tab and Ctrl+Shift+Tab, which fields
// and views pass on, step to the next or previous panel in the dock's order.
FocusScope {
    id: root

    required property string output

    // The panel views by their registry id (viewId): the core's, then the
    // modules'; the first view of an id wins (a module's panel never takes
    // a core view's place)
    readonly property var panels: {
        const map = {};
        for (const list of [panelViews.children, modulePanels.children]) {
            for (const child of list) {
                const view = child as PanelView;
                if (view && !(view.viewId in map))
                    map[view.viewId] = view;
            }
        }
        return map;
    }
    readonly property IslandView header: IslandState.mode === "rest" ? rest : IslandState.mode === "peek" ? (IslandState.peekSlot === 0 ? peekA : peekB) : bar
    readonly property IslandView panel: panels[IslandState.mode] ?? null
    readonly property bool wantsKeyboard: panel ? panel.wantsKeyboard : false

    // 0.9 of the bar, between panelMinWidth and panelMaxWidth, never wider
    // than the bar. Fixed while a panel is open: a switch to another panel
    // keeps the width (only the height moves); it follows the bar again
    // once the island is back at the bar or rest.
    property real panelWidth: 0

    Binding {
        target: root
        property: "panelWidth"
        when: root.panel === null
        value: Math.min(bar.implicitWidth - Theme.lipClearance, Math.max(Theme.panelMinWidth, Math.min(Theme.panelMaxWidth, Math.round(bar.implicitWidth * Theme.panelWidthRatio))))
        restoreMode: Binding.RestoreNone
    }

    // The outline's animated numbers (IslandShape): the header's corner
    // radius; the lip's width, the dock's band in it and the panel's frame
    property real cornerRadius: header.radius
    property real lipWidth: panel ? panelWidth : dock.implicitWidth
    property real lipBand: header === bar ? Theme.dockHeight + 2 * Theme.dockMargin : 0
    // The panel's height; a filtering list retargets the running animation
    // (resizeDuration) on every key, so the frame follows smoothly instead of
    // stepping one key behind (owner 2026-12-12: the debounce made it bounce)
    property real frameHeight: panels[IslandState.mode]?.implicitHeight ?? 0

    // The frame's inset grows with it, so the lip deepens smoothly
    readonly property real lipDepth: lipBand + frameHeight + Math.min(Theme.frameInset, frameHeight)

    // Height of the header and the lip together
    readonly property real extent: height + lipDepth

    focus: true
    Keys.onEscapePressed: IslandState.close()
    // Ctrl+Shift+Tab arrives as Backtab
    Keys.onPressed: event => {
        const tab = event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab;
        if (!tab || !(event.modifiers & Qt.ControlModifier) || !root.panel)
            return;
        IslandState.stepPanel(event.key === Qt.Key_Backtab || event.modifiers & Qt.ShiftModifier ? -1 : 1, true);
        event.accepted = true;
    }

    // A registry entry without a view opens only the bar; a view without an
    // entry never opens; an icon that is no Icons name shows nothing
    Component.onCompleted: {
        for (const id of Views.ids) {
            if (!(id in panels))
                console.warn(`island: ${id} has no view in IslandBody`);
        }
        for (const id of Object.keys(panels)) {
            if (!Views.ids.includes(id))
                console.warn(`island: the view ${id} has no entry in shell/registry/Views.qml`);
        }
        for (const v of Views.all) {
            if (typeof Icons[v.icon] !== "string")
                console.warn(`island: the view ${v.id}'s icon ${v.icon} is no name in theme/Icons.qml`);
        }
        IslandState.body = root;
    }
    // Hidden at rest over a fullscreen window: the notch fades out; a peek or
    // an opened state fades it back in while the shape morphs
    opacity: IslandState.hidden ? 0 : 1

    Behavior on opacity {
        NumberAnimation {
            duration: Theme.fadeOutDuration
            easing.type: Easing.OutCubic
        }
    }

    // The dock's x: centred, on a whole px so its glyphs stay sharp (the
    // tab is placed from it, so it sits exactly on the open glyph)
    readonly property real dockX: Math.round((width - dock.width) / 2)

    // The lip as drawn: Island sizes its hit area to the wider of it and the
    // header (IslandShape keeps it inside the header, also when a latched
    // panel is wider than a bar that narrowed)
    readonly property real drawerWidth: outline.lipWidth

    // The panel is latched at most bar - lipClearance wide (Theme), so the bar
    // never grows when a panel opens; if the bar narrows while a panel stays
    // open (a tray icon went), it keeps the room the latched lip needs
    width: header === bar && panel ? Math.max(header.implicitWidth, lipWidth + Theme.lipClearance) : header.implicitWidth
    height: header.implicitHeight
    y: header.attached ? 0 : Theme.floatGap

    Behavior on width {
        NumberAnimation {
            duration: Theme.morph(IslandState.motion)
            easing.type: Theme.morphCurve(IslandState.motion)
        }
    }
    Behavior on height {
        NumberAnimation {
            duration: Theme.morph(IslandState.motion)
            easing.type: Theme.morphCurve(IslandState.motion)
        }
    }
    Behavior on y {
        NumberAnimation {
            duration: Theme.morph(IslandState.motion)
            easing.type: Theme.morphCurve(IslandState.motion)
        }
    }
    Behavior on cornerRadius {
        NumberAnimation {
            duration: Theme.morph(IslandState.motion)
            easing.type: Theme.morphCurve(IslandState.motion)
        }
    }
    Behavior on lipWidth {
        NumberAnimation {
            duration: Theme.morph(IslandState.motion)
            easing.type: Theme.morphCurve(IslandState.motion)
        }
    }
    Behavior on lipBand {
        NumberAnimation {
            duration: Theme.morph(IslandState.motion)
            easing.type: Theme.morphCurve(IslandState.motion)
        }
    }
    Behavior on frameHeight {
        NumberAnimation {
            duration: Theme.morph(IslandState.motion)
            easing.type: Theme.morphCurve(IslandState.motion)
        }
    }

    // The outline, its edge at the top of the surface. Hanging from the edge
    // the fillets are full; they shrink as the header floats down.
    IslandShape {
        id: outline

        x: (root.width - width) / 2
        y: -root.y - outline.pad
        headerW: root.width
        headerH: root.height
        headerY: root.y
        cornerR: root.cornerRadius
        filletR: Theme.edgeFillet * Math.max(0, 1 - root.y / Theme.floatGap)
        // Never wider than the header leaves room for: the lip grows out
        // of the bar as the header widens and folds in as it narrows, so
        // the header's bottom corners keep their curve all the way
        // (IslandShape would square them to fit a wider lip)
        lipW: Math.max(0, Math.min(root.lipWidth, root.width - Theme.lipClearance))
        lipDepth: root.lipDepth
        frameH: root.frameHeight
        // Centred on the open icon (the last one while the frame closes); it
        // reaches one px above the icon's disc, and rises and sinks with the
        // frame. Placed from the glyph as drawn (the dock sits at dockX,
        // whole px). It slides only on a panel switch; opened from the bar
        // it is at its icon at once.
        tabX: root.dockX + dock.openCentre - root.width / 2

        Behavior on tabX {
            enabled: IslandState.motion === "switch"

            NumberAnimation {
                duration: Theme.morphSwitch
                easing.type: Theme.morphEasing
            }
        }
        // No tab for a panel without a dock icon; while closing (no panel)
        // the tab sinks with the frame where it was
        tabRise: dock.openShown || !root.panel ? Math.min(root.frameHeight, Theme.dockMargin + (Theme.dockHeight + Theme.dockItemSize) / 2 + 1) : 0
    }

    // The dock's band of the lip: cut by it while it folds up, and faded
    // with the bar, so the icons don't hang below the island while it closes
    Item {
        id: dockBand

        x: (root.width - width) / 2
        y: root.height
        width: outline.lipWidth
        height: root.lipBand
        clip: true

        Dock {
            id: dock

            panels: root.panels
            x: root.dockX - dockBand.x
            y: Theme.dockMargin
            opacity: root.header === bar ? 1 : 0

            // In quickly with the bar, out more slowly as the lip folds up
            // (only a close takes the bar away)
            Behavior on opacity {
                NumberAnimation {
                    duration: IslandState.motion === "close" ? Theme.dockFadeOut : Theme.dockFadeIn
                    easing.type: Easing.Linear
                }
            }
        }
    }

    // The panel in the frame. Views keep their final size, so the frame
    // reveals them as it grows.
    Item {
        x: (root.width - width) / 2
        y: root.height + root.lipDepth - Math.min(Theme.frameInset, root.frameHeight) - height
        width: Math.max(0, outline.lipWidth - 2 * Theme.frameInset)
        height: root.frameHeight
        clip: true

        Item {
            id: panelViews

            anchors.horizontalCenter: parent.horizontalCenter
            width: root.panelWidth - 2 * Theme.frameInset
            height: parent.height

            LauncherView {
                id: launcher
                viewId: "launcher"
                active: root.panel === launcher
            }
            SoundView {
                id: sound
                viewId: "sound"
                active: root.panel === sound
            }
            NetworkView {
                id: network
                viewId: "network"
                active: root.panel === network
            }
            NotificationsView {
                id: notifications
                viewId: "notifications"
                active: root.panel === notifications
            }
            ClipboardView {
                id: clipboard
                viewId: "clipboard"
                active: root.panel === clipboard
            }
            WallpaperView {
                id: wallpaper
                viewId: "wallpaper"
                active: root.panel === wallpaper
            }
            PowerView {
                id: power
                viewId: "power"
                active: root.panel === power
            }
            MediaView {
                id: media
                viewId: "media"
                active: root.panel === media
            }
            VpnView {
                id: vpn
                viewId: "vpn"
                active: root.panel === vpn
            }
            ServerView {
                id: server
                viewId: "server"
                active: root.panel === server
            }
            TrayView {
                id: tray
                viewId: "tray"
                active: root.panel === tray
            }
            Panels {
                id: modulePanels
                current: root.panel
            }
        }
    }

    // Views keep their own size and stay centred, so the shape reveals them
    // while it grows instead of squeezing them
    Item {
        anchors.fill: parent
        clip: true

        RestView {
            id: rest
            anchors.centerIn: parent
            output: root.output
            // Gone while hidden, so the dots don't flash under a peek that
            // comes in over a fullscreen window
            active: root.header === rest && !IslandState.hidden
        }

        PeekView {
            id: peekA
            anchors.centerIn: parent
            slot: 0
            active: root.header === peekA
        }

        PeekView {
            id: peekB
            anchors.centerIn: parent
            slot: 1
            active: root.header === peekB
        }

        BarView {
            id: bar
            anchors.centerIn: parent
            output: root.output
            active: root.header === bar
        }
    }
}
