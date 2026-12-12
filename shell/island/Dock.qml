pragma ComponentBehavior: Bound

import QtQuick

import qs.registry
import qs.services
import qs.theme

// Icons in the lip of the island under the bar, one per state, in the
// sections of dock.sections (Settings.dockSections) with a divider between
// two sections. A panel opens below it, so the icons stay put whatever state
// is open. A state that is off (island.states, vpn.enable, server.enable)
// has no icon, nor media without a player under dock.media "auto"
// (IslandState.docked); a section left without icons drops with its divider.
// Each icon is its view's registry icon (shell/registry/Views.qml) unless
// `live` shows its state. With a panel open, scrolling over the dock steps
// to the previous or next panel in the dock's order.
Item {
    id: root

    // The icons that show a state, by view id: a path, color, count or
    // pulses in place of the registry icon, the dim ink and no count.
    // Sound: struck out while muted. Network: Wi-Fi arcs while on Wi-Fi, a
    // port on wired only, struck-out arcs offline (muted, not red); red when
    // NetworkManager sees limited access or a portal. VPN: green while
    // connected. Server: red while unreachable. Notifications: the unread
    // count (dock.badges), pulsing once when one arrives while the bar or a
    // panel is open.
    readonly property var live: {
        const wifi = Network.activeName !== "";
        const connected = wifi || Network.wiredConnected || Network.online;
        return {
            sound: {
                path: Audio.muted ? Icons.volumeX : Icons.volume2
            },
            network: {
                path: !wifi && Network.wiredConnected ? Icons.ethernetPort : connected ? Icons.wifi : Icons.wifiOff,
                color: Network.limited ? Theme.bad : connected ? Theme.inkDim : Theme.inkMuted
            },
            vpn: {
                color: Vpn.connected ? Theme.good : Theme.inkMuted
            },
            server: {
                color: Server.reachable ? Theme.inkDim : Theme.bad
            },
            notifications: {
                count: Settings.dock.badges ? Notifications.unread : 0,
                pulses: root.pulses
            }
        };
    }

    // Notifications that arrived while the bar or a panel was open (the
    // bell's badge pulses for each)
    property int pulses: 0

    Connections {
        target: Notifications

        function onArrived(): void {
            if (IslandState.rank(IslandState.mode) >= 2)
                root.pulses++;
        }
    }

    // Wheel deltas summed towards one notch (120, QWheelEvent's unit for one
    // step of a mouse wheel; a touchpad sends many small ones)
    property real wheelSum: 0

    // Up: the previous panel, down: the next, the way the wheel turns also
    // under natural scrolling (inverted). After a step the deltas of
    // dockScrollGap are dropped.
    function scrolled(event: WheelEvent): void {
        if (wheelGap.running)
            return;
        const d = event.angleDelta.y * (event.inverted ? -1 : 1);
        // A turn the other way starts over
        if (d * wheelSum < 0)
            wheelSum = 0;
        wheelSum += d;
        if (Math.abs(wheelSum) < 120)
            return;
        const step = wheelSum > 0 ? -1 : 1;
        wheelSum = 0;
        wheelGap.restart();
        IslandState.stepPanel(step, false);
    }

    // The open icon's glyph centre, for the frame's tab (IslandShape); it
    // keeps the last one while no icon is open, so a sinking tab stays in
    // place
    property real openCentre: 0

    // The ids of each section that has an icon, in order (IslandState keeps
    // them: a panel switch slides the way its icons lie)
    readonly property var sections: IslandState.dockSections

    // The open state has an icon here: a panel opened by keybind or IPC whose
    // view isn't in dock.sections gets no tab (openCentre would be stale)
    readonly property bool openShown: sections.some(items => items.includes(IslandState.mode))

    implicitWidth: row.implicitWidth + 2 * Theme.dockPadding
    implicitHeight: Theme.dockHeight

    // Only with a panel open; nothing to step from the bar. The vertical
    // wheel only: a horizontal one does nothing.
    WheelHandler {
        target: null
        enabled: IslandState.rank(IslandState.mode) === 3
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onEnabledChanged: root.wheelSum = 0
        onWheel: event => root.scrolled(event)
    }

    Timer {
        id: wheelGap

        interval: Theme.dockScrollGap
    }

    Row {
        id: row

        anchors.centerIn: parent

        Repeater {
            model: root.sections

            // One section: a divider before it unless it is the first, then
            // its icons
            Row {
                id: section

                required property var modelData
                required property int index

                Item {
                    visible: section.index > 0
                    width: 1 + 2 * Theme.dockGroupGap
                    height: Theme.dockItemSize

                    Rectangle {
                        anchors.centerIn: parent
                        width: 1
                        height: Theme.dockDividerHeight
                        color: Theme.divider
                    }
                }

                Row {
                    id: icons

                    spacing: Theme.dockIconSpacing

                    Repeater {
                        model: section.modelData

                        DockItem {
                            id: item

                            required property string modelData
                            readonly property var shows: root.live[modelData] ?? {}

                            mode: modelData
                            title: Views.byId(modelData)?.title ?? modelData
                            path: shows.path ?? Icons[Views.byId(modelData)?.icon] ?? ""
                            color: shows.color ?? Theme.inkDim
                            count: shows.count ?? 0
                            pulses: shows.pulses ?? 0
                            // The sections changing (a state turned on or
                            // off, a player coming or going under dock.media
                            // "auto") tear the delegates down, and this binding
                            // runs once more with its section already gone
                            centreInDock: section && icons ? row.x + section.x + icons.x + x + glyphCentre : 0

                            Binding {
                                target: root
                                property: "openCentre"
                                value: item.centreInDock
                                when: item.open
                                restoreMode: Binding.RestoreNone
                            }
                        }
                    }
                }
            }
        }
    }
}
