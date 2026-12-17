pragma ComponentBehavior: Bound

import QtQuick

import qs.services
import qs.theme
import qs.widgets

// One monitor's lock screen: the background (lock.background), a hidden text
// field that takes the keyboard, and on the main monitor the face. Every
// monitor's field feeds the one Lock.buffer, so typing works on whichever
// monitor has the keyboard (niri gives it to the lock surface under the
// cursor).
//
// The face (lock.input): "field", GDM's layout: at rest the clock and the
// date; a key (already typed) or a click brings up the prompt (Lock.prompt):
// the clock shrinks and moves up, the picture and the name fade in, then the
// field; without lock.clock the prompt is always up. "ring": the clock, the
// date and swaylock's ring, always. Under the field or the ring one line:
// PAM's message, else a wrong password, else the check running, else (ring)
// Escape's clear, else Caps Lock; it keeps its height when empty.
//
// The field is a real TextInput, so dead keys and compose sequences work
// (they arrive as input-method text, not as key events with text). It never
// shows anything (NoEcho, transparent) and tells the input method the text is
// sensitive. Tab switches the keyboard layout (with more than one). Painted at
// once (no loaders, no async work on the default path): niri waits at most a
// second for every lock surface.
Item {
    id: root

    // The monitor's output name, for the wallpaper background
    property string output: ""
    // The face here
    property bool main: false
    // What it shows: the Lock service, or LeaveCurtain's still copy of it
    property var source: Lock
    // Takes keys and clicks (not in LeaveCurtain)
    property bool interactive: true

    readonly property bool ring: Settings.lock.input === "ring"
    readonly property bool clock: Settings.lock.clock
    // The field face's prompt is up
    readonly property bool prompted: source.prompt || !clock

    // The line under the field or the ring: [text, colour, Caps Lock glyph]
    readonly property var line: {
        if (source.message !== "")
            return [source.message, source.messageIsError ? Theme.bad : Theme.inkDim, false];
        if (source.state === "wrong")
            return ["Wrong password", Theme.bad, false];
        if (source.state === "verifying")
            return [ring ? "Verifying" : "Checking…", Theme.inkDim, false];
        if (ring && source.state === "cleared")
            return ["Cleared", Theme.inkDim, false];
        if (source.capsLock)
            return ["Caps Lock is on", Theme.warn, true];
        return ["", Theme.inkDim, false];
    }

    LockBackground {
        anchors.fill: parent
        output: root.output
    }

    TextInput {
        id: input

        width: 1
        height: 1
        opacity: 0
        enabled: root.interactive
        focus: root.interactive
        // Nothing to type while PAM checks or after it accepted
        readOnly: Lock.state === "verifying" || Lock.state === "success"
        echoMode: TextInput.NoEcho
        cursorVisible: false
        inputMethodHints: Qt.ImhSensitiveData | Qt.ImhHiddenText | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase

        onTextChanged: Lock.input(text)

        // Any key wakes the prompt; the key itself still types
        Keys.onPressed: event => {
            Lock.wake();
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                Lock.submit();
                event.accepted = true;
            } else if (event.key === Qt.Key_Escape) {
                Lock.clear();
                event.accepted = true;
            } else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
                // Kept here either way: the focus must not move on
                if (Compositor.layoutCount > 1)
                    Compositor.switchLayout(1);
                event.accepted = true;
            }
        }

        Component.onCompleted: {
            if (!root.interactive)
                return;
            text = Lock.buffer;
            forceActiveFocus();
        }
    }

    // What another monitor's field typed, and the clears on Enter and Escape
    Connections {
        target: root.interactive ? Lock : null

        function onBufferChanged(): void {
            if (input.text !== Lock.buffer)
                input.text = Lock.buffer;
        }
    }

    // A click wakes the prompt and must not take the focus from the field
    MouseArea {
        anchors.fill: parent
        enabled: root.interactive
        onClicked: {
            Lock.wake();
            input.forceActiveFocus();
        }
    }

    component Line: Row {
        id: lineRow

        required property real maxWidth

        spacing: Theme.chipGap

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.line[2]
            path: Icons.keyboard
            color: Theme.warn
        }

        // " " keeps the line's height while it is empty
        Label {
            width: Math.min(implicitWidth, lineRow.maxWidth)
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            text: root.line[0] !== "" ? root.line[0] : " "
            color: root.line[1]
        }
    }

    // lock.input "field"
    Item {
        id: face

        anchors.fill: parent
        visible: root.main && !root.ring

        // The prompt's block, centred: the clock (in its prompt size), the
        // picture, the name and the field; the line under the field hangs
        // below it, so a message never moves the rest
        readonly property real promptClockHeight: root.clock ? promptMetrics.height + date.implicitHeight + Theme.lockAvatarGap : 0
        readonly property real promptHeight: promptClockHeight + who.implicitHeight + Theme.lockNameGap + Theme.lockFieldHeight

        // 0 at rest, 1 with the prompt up; the clock's size and top follow
        // it. Animated only on a change of root.prompted (set without a
        // binding: a binding would jump to the end before the animation
        // starts)
        property real progress: 0
        readonly property real restTop: (height - restMetrics.height - date.implicitHeight) / 2
        readonly property real promptTop: (height - promptHeight) / 2
        readonly property real clockPx: Theme.lockClockSize + progress * (Theme.lockPromptClockSize - Theme.lockClockSize)
        readonly property real clockY: restTop + progress * (promptTop - restTop)

        Component.onCompleted: {
            progress = root.prompted ? 1 : 0;
            who.opacity = progress;
            entry.opacity = progress;
        }

        Connections {
            target: root

            function onPromptedChanged(): void {
                promptMotion.to = root.prompted ? 1 : 0;
                promptMotion.restart();
                if (root.prompted) {
                    leave.stop();
                    arrive.restart();
                } else {
                    arrive.stop();
                    leave.restart();
                }
            }
        }

        NumberAnimation {
            id: promptMotion

            target: face
            property: "progress"
            duration: Theme.lockPrompt
            easing.type: Theme.lockPromptEasing
        }

        // The picture and the name, then the field
        ParallelAnimation {
            id: arrive

            SequentialAnimation {
                PauseAnimation {
                    duration: Theme.contentDelay
                }
                NumberAnimation {
                    target: who
                    property: "opacity"
                    to: 1
                    duration: Theme.fadeInDuration
                }
            }
            SequentialAnimation {
                PauseAnimation {
                    duration: 2 * Theme.contentDelay
                }
                NumberAnimation {
                    target: entry
                    property: "opacity"
                    to: 1
                    duration: Theme.fadeInDuration
                }
            }
        }

        ParallelAnimation {
            id: leave

            NumberAnimation {
                target: who
                property: "opacity"
                to: 0
                duration: Theme.fadeOutDuration
            }
            NumberAnimation {
                target: entry
                property: "opacity"
                to: 0
                duration: Theme.fadeOutDuration
            }
        }

        FontMetrics {
            id: restMetrics

            font.family: Theme.font
            font.pixelSize: Theme.lockClockSize
            font.weight: Font.Bold
        }

        FontMetrics {
            id: promptMetrics

            font.family: Theme.font
            font.pixelSize: Theme.lockPromptClockSize
            font.weight: Font.Bold
        }

        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            y: face.clockY
            visible: root.clock

            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Clock.time
                tabular: true
                font.pixelSize: Math.round(face.clockPx)
                font.weight: Font.Bold
            }

            Label {
                id: date

                anchors.horizontalCenter: parent.horizontalCenter
                text: Clock.longDate
                font.pixelSize: Theme.lockDateSize
                font.weight: Font.DemiBold
            }
        }

        Column {
            id: prompt

            anchors.horizontalCenter: parent.horizontalCenter
            y: (face.height - face.promptHeight) / 2 + face.promptClockHeight
            visible: root.prompted || leave.running

            Column {
                id: who

                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Theme.lockNameGap

                LockAvatar {
                    anchors.horizontalCenter: parent.horizontalCenter
                }

                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.min(implicitWidth, Theme.lockFieldWidth)
                    text: Account.name
                    font.pixelSize: Theme.titleFontSize
                    font.weight: Font.Bold
                }
            }

            Column {
                id: entry

                anchors.horizontalCenter: parent.horizontalCenter
                topPadding: Theme.lockNameGap
                spacing: Theme.lockNameGap

                LockField {
                    anchors.horizontalCenter: parent.horizontalCenter
                    source: root.source
                    shown: face.visible && root.prompted && root.interactive
                }

                Line {
                    anchors.horizontalCenter: parent.horizontalCenter
                    maxWidth: Theme.lockFieldWidth * 1.5
                }
            }
        }
    }

    // lock.input "ring"
    Column {
        anchors.centerIn: parent
        visible: root.main && root.ring
        spacing: Theme.lockGap

        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: root.clock

            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Clock.time
                tabular: true
                font.pixelSize: Theme.lockRingClockSize
            }

            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Clock.date
                color: Theme.inkDim
                font.pixelSize: Theme.lockRingDateSize
            }
        }

        Ring {
            anchors.horizontalCenter: parent.horizontalCenter
            source: root.source
        }

        Column {
            anchors.horizontalCenter: parent.horizontalCenter

            Line {
                anchors.horizontalCenter: parent.horizontalCenter
                maxWidth: Math.min(Theme.lockFieldWidth * 1.5, root.width - 2 * Theme.lockGap)
            }

            // The layout's short name, with more than one
            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: Compositor.layoutCount > 1
                text: Compositor.layoutShort
                color: Theme.inkDim
                font.weight: Font.Bold
            }
        }
    }
}
