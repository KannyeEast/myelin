import QtQuick
import Quickshell
import Quickshell.Wayland

import qs.services
import qs.theme

// One monitor's lock screen as it was when PAM accepted, kept a moment
// after the unlock so it fades out instead of vanishing: an overlay layer
// surface (namespace "myelin-unlock") under the session lock, mapped while
// the field fills, showing the same background and, on the main monitor, the
// face with the filled field (a still copy of Lock, taken when it is made).
// Once the lock has ended it fades out over lockLeaveFade; LockScreen removes
// it then. It takes no input and no keyboard.
// qmllint disable uncreatable-type
PanelWindow {
    // qmllint enable uncreatable-type
    id: root

    property bool main: false

    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "myelin-unlock"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    // Clicks and the pointer reach the windows below
    mask: Region {}

    // Lock as it was when PAM accepted; nothing typed, nothing to say
    QtObject {
        id: still

        property string state: "success"
        property bool prompt: true
        property int checking: 0
        property int length: 0
        property bool capsLock: false
        property string message: ""
        property bool messageIsError: false
        property int strokes: 0
        property bool lastBackspace: false
    }

    LockContent {
        id: content

        anchors.fill: parent
        // qmllint disable missing-property
        output: root.screen ? root.screen.name : ""
        // qmllint enable missing-property
        main: root.main
        source: still
        interactive: false
    }

    NumberAnimation {
        id: fade

        target: content
        property: "opacity"
        to: 0
        duration: Theme.lockLeaveFade
    }

    Connections {
        target: Lock

        function onActiveChanged(): void {
            if (!Lock.active)
                fade.restart();
        }
    }

    Component.onCompleted: {
        still.checking = Lock.checking;
        still.prompt = Lock.prompt;
        if (!Lock.active)
            fade.restart();
    }
}
