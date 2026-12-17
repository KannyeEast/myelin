import QtQuick

import qs.services
import qs.theme
import qs.widgets

// One monitor's lock screen: the background (lock.background), a hidden text
// field that takes the keyboard, and on the main monitor the clock, the date
// and the password ring (swaylock's look). Every monitor's field feeds the one
// Lock.buffer, so typing works on whichever monitor has the keyboard (niri
// gives it to the lock surface under the cursor).
//
// The field is a real TextInput, so dead keys and compose sequences work
// (they arrive as input-method text, not as key events with text). It never
// shows anything (NoEcho, transparent) and tells the input method the text is
// sensitive. Painted at once (no loaders, no async work on the default path):
// niri waits at most a second for every lock surface.
Item {
    id: root

    // The monitor's output name, for the wallpaper background
    property string output: ""
    // Clock, date and ring here
    property bool main: false

    // lock.background "wallpaper", and something gives one (Bus.wallpaper);
    // without it the ground alone, as with "color"
    readonly property bool wallpaper: Settings.lock.background === "wallpaper" && Bus.wallpaper !== null

    Rectangle {
        anchors.fill: parent
        color: Theme.ground
    }

    // The wallpaper of this monitor, dimmed. Loads asynchronously over the
    // colour, so the first frame doesn't wait for it.
    Image {
        anchors.fill: parent
        visible: root.wallpaper
        source: root.wallpaper ? Bus.wallpaperFor(root.output) : ""
        asynchronous: true
        fillMode: Image.PreserveAspectCrop
        sourceSize.width: width
        sourceSize.height: height
    }

    Rectangle {
        anchors.fill: parent
        visible: root.wallpaper
        color: Theme.lockDim
    }

    TextInput {
        id: input

        width: 1
        height: 1
        opacity: 0
        focus: true
        // Nothing to type while PAM checks or after it accepted
        readOnly: Lock.state === "verifying" || Lock.state === "success"
        echoMode: TextInput.NoEcho
        cursorVisible: false
        inputMethodHints: Qt.ImhSensitiveData | Qt.ImhHiddenText | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase

        onTextChanged: Lock.input(text)

        Keys.onPressed: event => {
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                Lock.submit();
                event.accepted = true;
            } else if (event.key === Qt.Key_Escape) {
                Lock.clear();
                event.accepted = true;
            }
        }

        Component.onCompleted: {
            text = Lock.buffer;
            forceActiveFocus();
        }
    }

    // What another monitor's field typed, and the clears on Enter and Escape
    Connections {
        target: Lock

        function onBufferChanged(): void {
            if (input.text !== Lock.buffer)
                input.text = Lock.buffer;
        }
    }

    // A click must not take the focus from the field
    MouseArea {
        anchors.fill: parent
        onClicked: input.forceActiveFocus()
    }

    Column {
        anchors.centerIn: parent
        visible: root.main
        spacing: Theme.lockGap

        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: Settings.lock.clock

            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Clock.time
                tabular: true
                font.pixelSize: Theme.lockClockSize
            }

            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Clock.date
                color: Theme.inkDim
                font.pixelSize: Theme.lockDateSize
            }
        }

        Ring {
            anchors.horizontalCenter: parent.horizontalCenter
        }

        // PAM's own text (an account locked, a second prompt); the line keeps
        // its height so the ring doesn't move
        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(implicitWidth, root.width - 2 * Theme.lockGap)
            horizontalAlignment: Text.AlignHCenter
            text: Lock.message !== "" ? Lock.message : " "
            color: Lock.messageIsError ? Theme.bad : Theme.inkDim
            font.pixelSize: Theme.lockDateSize
        }
    }
}
