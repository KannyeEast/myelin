pragma Singleton

import QtQuick
import Quickshell

// Gallery fixture for services/Lock.qml: the world's lock state (idle,
// typing, verifying, wrong, cleared, success; the prompt, how many
// characters are typed or being checked, Caps Lock, a message), nothing
// locks; the gallery draws LockContent itself.
Singleton {
    id: root

    readonly property var data: Fixture.world.lock ?? {}

    property bool wanted: false
    property bool active: false
    property bool secure: false
    property int leaveDelay: 0
    readonly property string buffer: data.buffer ?? ""
    readonly property int length: data.length ?? buffer.length
    readonly property string state: data.state ?? "idle"
    readonly property bool prompt: data.prompt ?? false
    readonly property int checking: data.checking ?? 0
    readonly property bool capsLock: data.capsLock ?? false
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

    function wake(): void {
    }

    function input(text: string): void {
    }

    function clear(): void {
    }

    function submit(): void {
    }
}
