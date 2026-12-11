pragma Singleton

import QtQuick
import Quickshell

// Gallery fixture for services/Compositor.qml: the world's workspaces (on
// every output) and fullscreen flag; actions do nothing.
Singleton {
    id: root

    readonly property var data: Fixture.world.compositor ?? {}

    readonly property string backend: "gallery"
    readonly property var workspaces: data.workspaces ?? []
    readonly property string focusedOutput: data.focusedOutput ?? ""
    readonly property bool fullscreen: data.fullscreen ?? false

    property string restoreTarget: ""

    function fullscreenOn(output: string): bool {
        return fullscreen;
    }

    function workspacesOn(output: string): var {
        return workspaces.map(ws => ({
                    id: ws.id,
                    active: ws.active ?? false,
                    urgent: ws.urgent ?? false
                }));
    }

    function focusWorkspace(id: var): void {
    }

    function focusOutput(name: string): void {
    }

    function restoreFocus(name: string): void {
    }

    function cancelRestore(): bool {
        return false;
    }

    function powerOffMonitors(): void {
    }

    function powerOnMonitors(): void {
    }

    function quit(): void {
    }
}
