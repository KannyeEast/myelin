pragma Singleton

import QtQuick
import Quickshell

// Gallery fixture for services/Lock.qml: the world's lock state (idle,
// typing, verifying, wrong, cleared; message), nothing locks; the gallery
// draws LockContent itself.
Singleton {
    id: root

    readonly property var data: Fixture.world.lock ?? {}

    property bool wanted: false
    property bool active: false
    property bool secure: false
    readonly property string buffer: data.buffer ?? ""
    readonly property string state: data.state ?? "idle"
    readonly property int strokes: data.strokes ?? 0
    readonly property bool lastBackspace: data.lastBackspace ?? false
    readonly property string message: data.message ?? ""
    readonly property bool messageIsError: data.error ?? false

    function lock(): void {
    }

    function adopt(): void {
    }

    function report(isActive: bool, isSecure: bool): void {
    }

    function input(text: string): void {
    }

    function clear(): void {
    }

    function submit(): void {
    }
}
