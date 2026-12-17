pragma Singleton

import QtQuick
import Quickshell

import qs.services
import qs.theme

// The caption slot (design Bar, "The caption slot"): the island's only
// tooltip. A hovered item names itself (and its one fact) in the bar's
// centre zone, in place of the clock; BarCaption draws it. Items call show()
// and hide() through a CaptionSource, which also hides on destruction.
//
// Timing: a caption shows after Theme.captionDelay of hover, so passing over
// does nothing; while one shows (also while it waits to go), another item's
// show() swaps it at once; the clock returns Theme.captionReturn after the
// last hide(). hide() from anyone but the item showing or waiting does
// nothing. Everything resets when the island leaves the bar and its panels,
// and with bar.caption off nothing shows.
Singleton {
    id: root

    // A caption shows (BarView cross-fades the clock out)
    property bool active: false
    // What it shows: icon (an Icons path, an image URL, or ""), name (ink)
    // and detail (dim, after a " · "). Kept after a reset, so the caption
    // fades out as it was.
    property string icon: ""
    property string name: ""
    property string detail: ""
    // Its width as drawn after elision, icon included (BarCaption sets it)
    property real contentWidth: 0

    // Whose caption shows or waits for captionDelay; null for none
    property var owner: null
    property var pending: null

    readonly property bool enabled: Settings.bar.caption

    onEnabledChanged: if (!enabled)
        reset()

    // Shows `owner`'s caption, or updates it if it is the one showing or
    // waiting
    function show(owner: var, icon: string, name: string, detail: string): void {
        if (!enabled || IslandState.rank(IslandState.mode) < 2)
            return;
        if (active) {
            delay.stop();
            back.stop();
            pending = null;
            root.owner = owner;
            set(icon, name, detail);
            return;
        }
        const waiting = pending !== null && pending.owner === owner;
        pending = {
            owner: owner,
            icon: icon,
            name: name,
            detail: detail
        };
        if (!waiting)
            delay.restart();
    }

    // The pointer left `owner`: its caption goes after captionReturn, or
    // stops waiting
    function hide(owner: var): void {
        if (active && root.owner === owner)
            back.restart();
        else if (pending !== null && pending.owner === owner) {
            delay.stop();
            pending = null;
        }
    }

    // Back to the clock at once
    function reset(): void {
        delay.stop();
        back.stop();
        pending = null;
        owner = null;
        active = false;
    }

    function set(icon: string, name: string, detail: string): void {
        root.icon = icon;
        root.name = name;
        root.detail = detail;
    }

    // Peeks and rest have no bar
    Connections {
        target: IslandState

        function onModeChanged(): void {
            if (IslandState.rank(IslandState.mode) < 2)
                root.reset();
        }
    }

    Timer {
        id: delay

        interval: Theme.captionDelay
        onTriggered: {
            const p = root.pending;
            if (p === null)
                return;
            root.pending = null;
            root.owner = p.owner;
            root.set(p.icon, p.name, p.detail);
            root.active = true;
        }
    }

    Timer {
        id: back

        interval: Theme.captionReturn
        onTriggered: root.reset()
    }
}
