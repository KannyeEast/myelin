import QtQuick
import QtQuick.Effects

import qs.registry
import qs.theme
import qs.island.views

// The morphing shape. The header is the Rest notch, a peek or the bar: it takes
// size, position and corner radii from its view and animates towards them.
// Under the bar hangs a drawer with the dock at its top, which never moves;
// states with more to show open their panel below the dock. Views cross-fade
// inside the header and the panel.
// The root is the island's focus scope: it holds the keyboard focus whenever
// no text field does (also after a focused field hides), and Escape that no
// field took closes the island.
FocusScope {
    id: root

    required property string output

    // The panel views by their registry id (viewId)
    readonly property var panels: {
        const map = {};
        for (const child of panelViews.children) {
            const view = child as PanelView;
            if (view)
                map[view.viewId] = view;
        }
        return map;
    }
    readonly property IslandView header: IslandState.mode === "rest" ? rest : IslandState.mode === "peek" ? peek : bar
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
        value: Math.min(bar.implicitWidth, Math.max(Theme.panelMinWidth, Math.min(Theme.panelMaxWidth, Math.round(bar.implicitWidth * Theme.panelWidthRatio))))
        restoreMode: Binding.RestoreNone
    }

    // Height of the header and the drawer together
    readonly property real extent: Math.max(height, drawer.y + drawer.height)

    readonly property real topRadius: header.attached ? 0 : header.radius

    focus: true
    Keys.onEscapePressed: IslandState.close()

    // A registry entry without a view opens only the bar; a view without an
    // entry never opens
    Component.onCompleted: {
        for (const id of Views.ids) {
            if (!(id in panels))
                console.warn(`island: ${id} has no view in IslandBody`);
        }
        for (const id of Object.keys(panels)) {
            if (!Views.ids.includes(id))
                console.warn(`island: the view ${id} has no entry in shell/registry/Views.qml`);
        }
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

    // The drawer can be wider than the header (a panel's width stays latched
    // while the bar narrows): Island sizes its hit area to the wider one
    readonly property real drawerWidth: drawer.width

    width: header.implicitWidth
    height: header.implicitHeight
    y: header.attached ? 0 : Theme.floatGap

    Behavior on width {
        NumberAnimation {
            duration: Theme.morphDuration
            easing.type: Theme.morphEasing
        }
    }
    Behavior on height {
        NumberAnimation {
            duration: Theme.morphDuration
            easing.type: Theme.morphEasing
        }
    }
    Behavior on y {
        NumberAnimation {
            duration: Theme.morphDuration
            easing.type: Theme.morphEasing
        }
    }

    // Behind the header, which covers its top edge
    Item {
        id: drawer

        z: -1
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.height - Theme.panelTuck
        width: root.panel ? root.panelWidth : dock.implicitWidth
        height: root.header === bar ? Theme.panelTuck + Theme.dockHeight + (root.panel ? root.panel.implicitHeight : 0) : 0
        visible: height > 0

        Behavior on width {
            NumberAnimation {
                duration: Theme.morphDuration
                easing.type: Theme.morphEasing
            }
        }
        Behavior on height {
            NumberAnimation {
                duration: Theme.morphDuration
                easing.type: Theme.morphEasing
            }
        }

        RectangularShadow {
            anchors.fill: parent
            radius: Theme.lipRadius
            offset.y: 16
            blur: 36
            spread: -10
            color: Theme.shadow
        }

        Rectangle {
            anchors.fill: parent
            color: Theme.sunken
            border.color: Theme.border
            border.width: 1
            bottomLeftRadius: Theme.lipRadius
            bottomRightRadius: Theme.lipRadius
        }

        // Views keep their final size, so the panel reveals them as it grows
        Item {
            anchors.fill: parent
            anchors.topMargin: Theme.panelTuck + Theme.dockHeight
            clip: true

            Item {
                id: panelViews

                anchors.horizontalCenter: parent.horizontalCenter
                width: root.panelWidth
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
            }
        }

        // Cut by the drawer while it folds up, and faded with the bar, so the
        // icons don't hang below the island while it closes
        Item {
            anchors.fill: parent
            clip: true

            Dock {
                id: dock

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.topMargin: Theme.panelTuck
                separated: root.panel !== null
                opacity: root.header === bar ? 1 : 0

                // One duration both ways: a Behavior reads a duration bound to
                // the same condition before it updates
                Behavior on opacity {
                    NumberAnimation {
                        duration: Theme.fadeOutDuration
                        easing.type: Easing.OutCubic
                    }
                }
            }
        }
    }

    RectangularShadow {
        anchors.fill: shape
        radius: shape.bottomLeftRadius
        offset.y: 12
        blur: 28
        spread: -6
        color: Theme.shadow
    }

    Rectangle {
        id: shape

        anchors.fill: parent
        color: Theme.surface
        border.color: Theme.border
        border.width: 1
        topLeftRadius: root.topRadius
        topRightRadius: root.topRadius
        bottomLeftRadius: root.header.radius
        bottomRightRadius: root.header.radius

        Behavior on topLeftRadius {
            NumberAnimation {
                duration: Theme.morphDuration
                easing.type: Theme.morphEasing
            }
        }
        Behavior on topRightRadius {
            NumberAnimation {
                duration: Theme.morphDuration
                easing.type: Theme.morphEasing
            }
        }
        Behavior on bottomLeftRadius {
            NumberAnimation {
                duration: Theme.morphDuration
                easing.type: Theme.morphEasing
            }
        }
        Behavior on bottomRightRadius {
            NumberAnimation {
                duration: Theme.morphDuration
                easing.type: Theme.morphEasing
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
            id: peek
            anchors.centerIn: parent
            active: root.header === peek
        }

        BarView {
            id: bar
            anchors.centerIn: parent
            output: root.output
            active: root.header === bar
        }
    }
}
