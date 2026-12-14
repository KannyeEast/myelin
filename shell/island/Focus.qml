pragma Singleton

import QtQuick
import Quickshell

import qs.services

// The keyboard focus for a pinned island. niri gives a layer surface
// exclusive keyboard focus only on the focused output, so a keybind pressed
// on another monitor moves the focus to the island's monitor; otherwise
// Escape and typing would go nowhere. That output is remembered, and the
// focus goes back to it when the pinned state ends. Focus does not pin:
// open() and toggle() pin through IslandState first, island() follows a pin
// made elsewhere.
//
// Created by its first caller: until then focusReturn and
// Compositor.restoreTarget (set only by back()) are both "", so a pin or a
// close before that has nothing to keep or give back.
Singleton {
    id: root

    // The output island() took the keyboard focus from; "" when it took none
    property string focusReturn: ""

    // IslandState.open(mode), then the focus to the island
    function open(mode: string): void {
        IslandState.open(mode, false);
        island();
    }

    // IslandState.toggle(), then the focus to the island
    function toggle(): void {
        IslandState.toggle();
        island();
    }

    // After IslandState.open/toggle pinned a state: the focus to the island's
    // monitor when another one has it, and that output remembered for the way
    // back (back())
    function island(): void {
        const name = IslandState.output;
        if (IslandState.pinned && name !== "" && Compositor.focusedOutput !== "" && Compositor.focusedOutput !== name) {
            focusReturn = Compositor.focusedOutput;
            Compositor.focusOutput(name);
        }
    }

    // Pinned again (a keybind, dock or peek click, a pairing request) while
    // the focus was on its way back: the island takes the keyboard back, and
    // the way back is remembered for its next close. Without this the focus
    // would arrive on the other monitor and leave the open island without
    // the keyboard.
    function keep(): void {
        const target = Compositor.restoreTarget;
        if (target === "")
            return;
        const sent = Compositor.cancelRestore();
        focusReturn = target;
        const name = IslandState.output;
        if (sent && name !== "")
            Compositor.focusOutput(name);
    }

    // The pinned island closed (Escape, a pick, a launch, auto-close, a click
    // outside): with island.restoreFocus the focus goes back to the output
    // island() took it from, and the compositor focuses that output's active
    // window, the one that had the focus. Without it the focus would stay on
    // the window under the island (and a paste would land there). Not after a
    // click on another monitor (its catcher clears focusReturn), when a bind
    // moved the focus off the island's monitor meanwhile, or when that output
    // is gone.
    function back(): void {
        const target = focusReturn;
        focusReturn = "";
        const name = IslandState.output;
        if (target !== "" && Settings.islandRestoreFocus && Compositor.focusedOutput === name && hasOutput(target))
            Compositor.restoreFocus(target);
    }

    // A connected monitor has this output name
    function hasOutput(name: string): bool {
        for (const s of Quickshell.screens) {
            if (s.name === name)
                return true;
        }
        return false;
    }

    Connections {
        target: IslandState

        function onPinnedChanged(): void {
            if (!IslandState.pinned)
                root.back();
            else
                root.keep();
        }
    }
}
