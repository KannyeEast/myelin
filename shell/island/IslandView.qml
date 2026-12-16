import QtQuick

import qs.theme

// Base for the island's states. A view says how big the island should be
// (implicitWidth/implicitHeight) and fades in when it becomes the active one.
Item {
    id: root

    property bool active: false
    // Hanging from the top edge (rest notch, peeks) or floating below it
    property bool attached: false
    property real radius: implicitHeight / 2
    // Needs keyboard input while active (launcher, search, password fields)
    property bool wantsKeyboard: false
    // A window it opened has the keyboard (the network view's file chooser):
    // the island takes none, steps out of that window's way (nothing drawn,
    // no input) and stays open as it is until this ends
    property bool lendsKeyboard: false

    opacity: 0
    visible: opacity > 0
    enabled: active

    // Where the content sits while it comes or goes: contentRise up, or on
    // a panel switch contentSlide to one side (IslandState.motionDir: the
    // old view moves away from the new dock icon's side, the new one comes
    // from it)
    transform: Translate {
        id: shift
    }

    Component.onCompleted: opacity = active ? 1 : 0

    // Content arrives during the morph (design "Motion"): the view going
    // away fades out linearly at once; the one coming in starts
    // contentDelay later, while the shape is still landing. A peek swapping
    // places with one of the same size (motion "swap") cross-fades instead:
    // both at once, over crossFadeDuration, in place. Explicit animations,
    // not a Behavior: a Behavior reads durations bound to `active` before
    // they update, so each side got the other's timing. IslandState sets the
    // motion before the mode, so it is current here.
    onActiveChanged: {
        crossFade = IslandState.motion === "swap";
        const sideways = IslandState.motion === "switch";
        const slide = sideways ? IslandState.motionDir * Theme.contentSlide : 0;
        const rise = sideways || crossFade ? 0 : -Theme.contentRise;
        if (active) {
            fadeOut.stop();
            // A view that was gone starts from its side; one still fading
            // out turns around where it is
            if (opacity === 0) {
                shift.x = slide;
                shift.y = rise;
            }
            fadeIn.restart();
        } else {
            fadeIn.stop();
            outX.to = -slide;
            outY.to = rise;
            fadeOut.restart();
        }
    }

    // The last change of `active` was a cross-fade (set before the
    // animations start, which read it)
    property bool crossFade: false

    SequentialAnimation {
        id: fadeIn

        PauseAnimation {
            duration: root.crossFade ? 0 : Theme.contentDelay
        }
        ParallelAnimation {
            NumberAnimation {
                target: root
                property: "opacity"
                to: 1
                duration: root.crossFade ? Theme.crossFadeDuration : Theme.fadeInDuration
                easing.type: Easing.OutCubic
            }
            NumberAnimation {
                target: shift
                property: "x"
                to: 0
                duration: Theme.contentMove
                easing.type: Theme.morphEasing
            }
            NumberAnimation {
                target: shift
                property: "y"
                to: 0
                duration: Theme.contentMove
                easing.type: Theme.morphEasing
            }
        }
    }

    ParallelAnimation {
        id: fadeOut

        NumberAnimation {
            target: root
            property: "opacity"
            to: 0
            duration: root.crossFade ? Theme.crossFadeDuration : Theme.fadeOutDuration
            easing.type: Easing.Linear
        }
        NumberAnimation {
            id: outX

            target: shift
            property: "x"
            duration: Theme.fadeOutDuration
            easing.type: Easing.Linear
        }
        NumberAnimation {
            id: outY

            target: shift
            property: "y"
            duration: Theme.fadeOutDuration
            easing.type: Easing.Linear
        }
    }
}
