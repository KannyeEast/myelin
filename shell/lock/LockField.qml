import QtQuick

import qs.services
import qs.theme
import qs.widgets

// The lock screen's password field (lock.input "field"): a pill with a bullet
// per typed character and a caret, "Password" while empty; on the right the
// Caps Lock glyph (warn) while it is on and the layout's short name with more
// than one layout. Focused: an accent ring. Checking: dimmed, the submitted
// length's bullets, no ring. Wrong: a bad ring over a bad tint, two shakes.
// Accepted: filled with the accent over lockLeaveFill. It shows what Lock
// holds; the keys go to LockContent's hidden field.
Item {
    id: root

    // What it shows: the Lock service, or LeaveCurtain's still copy of it
    property var source: Lock

    readonly property string mode: source.state
    readonly property bool checking: mode === "verifying"
    readonly property bool success: mode === "success"
    readonly property bool wrong: mode === "wrong"
    // The submitted password's length while it is checked and after it
    // was accepted (the buffer is empty then)
    readonly property int bullets: checking || success ? source.checking : source.length
    readonly property bool layouts: Compositor.layoutCount > 1

    // On screen (the caret blinks only then)
    property bool shown: true

    // The caret shows from now (the gallery calls it before a grab)
    function restartBlink(): void {
        caret.on = true;
        blink.restart();
    }

    implicitWidth: Theme.lockFieldWidth
    implicitHeight: Theme.lockFieldHeight
    opacity: checking ? Theme.disabledOpacity : 1

    transform: Translate {
        id: shift
    }

    // Two shakes: out, back past the middle, out, home
    SequentialAnimation {
        id: shake

        NumberAnimation {
            target: shift
            property: "x"
            to: Theme.lockShake
            duration: Theme.lockShakeDuration / 4
        }
        NumberAnimation {
            target: shift
            property: "x"
            to: -Theme.lockShake
            duration: Theme.lockShakeDuration / 4
        }
        NumberAnimation {
            target: shift
            property: "x"
            to: Theme.lockShake
            duration: Theme.lockShakeDuration / 4
        }
        NumberAnimation {
            target: shift
            property: "x"
            to: 0
            duration: Theme.lockShakeDuration / 4
        }
    }

    Connections {
        target: root.source

        function onStateChanged(): void {
            if (root.source.state === "wrong")
                shake.restart();
        }
        function onLengthChanged(): void {
            root.restartBlink();
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: root.success ? Theme.accent : root.wrong ? Theme.badSoft : Theme.track
        border.width: root.checking || root.success ? 0 : Theme.focusRingWidth
        border.color: root.wrong ? Theme.bad : Theme.accentInk

        Behavior on color {
            ColorAnimation {
                duration: Theme.lockLeaveFill
            }
        }
    }

    Label {
        id: text

        anchors.verticalCenter: parent.verticalCenter
        x: Theme.lockFieldPadding
        width: Math.min(implicitWidth, side.x - x - Theme.lockFieldPadding)
        text: root.bullets > 0 ? "•".repeat(root.bullets) : "Password"
        color: root.bullets === 0 ? Theme.inkMuted : root.success ? Theme.inkOnAccent : Theme.ink
        elide: Text.ElideLeft
        font.pixelSize: Theme.fontSize
        font.letterSpacing: root.bullets > 0 ? Theme.lockBulletSpacing : 0
    }

    // After the bullets, before the placeholder
    Rectangle {
        id: caret

        property bool on: true

        anchors.verticalCenter: parent.verticalCenter
        x: root.bullets > 0 ? text.x + text.width + Theme.lockCaretWidth : text.x
        width: Theme.lockCaretWidth
        height: Theme.fontSize
        color: Theme.ink
        visible: on && !root.checking && !root.success
    }

    Timer {
        id: blink

        // The platform's blink (a full on-off cycle); 0: no blinking
        // qmllint disable missing-property
        interval: Qt.styleHints.cursorFlashTime / 2
        // qmllint enable missing-property
        repeat: true
        running: root.shown && interval > 0
        onTriggered: caret.on = !caret.on
    }

    Row {
        id: side

        anchors.verticalCenter: parent.verticalCenter
        x: parent.width - Theme.lockFieldPadding - width
        spacing: Theme.chipGap

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.source.capsLock
            path: Icons.keyboard
            color: Theme.warn
        }

        Label {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.layouts
            text: Compositor.layoutShort
            color: root.success ? Theme.inkOnAccent : Theme.inkDim
            font.pixelSize: Theme.smallFontSize
            font.weight: Font.Bold
        }
    }
}
