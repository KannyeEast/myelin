pragma Singleton

import QtQuick
import Quickshell

// A list scrolled so its selected row shows, with room past it: a list the
// keys move through scrolls before the selection reaches its edge, so the
// rows coming next show (Theme.scrollAhead rows, which the callers turn
// into px). The same room above and below; a list too short for it gets
// less, never so little that the row itself is cut. The wallpaper strip
// needs none: it keeps its selection in the middle. Its imports follow the
// rule of shell/lib/ (README, "Controls and patterns").
Singleton {
    // The content position (contentY) that shows `top` to `bottom` with
    // `ahead` px more on each side where the list has them, moved from
    // `contentY` as little as that takes; the top first where the span
    // doesn't fit. `height`, `contentHeight` and `originY` are the list's.
    function span(contentY: real, height: real, contentHeight: real, originY: real, top: real, bottom: real, ahead: real): real {
        const margin = Math.max(0, Math.min(ahead, (height - (bottom - top)) / 2));
        let y = contentY;
        if (bottom + margin > y + height)
            y = bottom + margin - height;
        if (top - margin < y)
            y = top - margin;
        return Math.max(originY, Math.min(y, originY + contentHeight - height));
    }

    // Row `i` of `list` in view with `ahead` px past it (span); the list
    // positions it first, which makes its row
    function index(list: ListView, i: int, ahead: real): void {
        list.positionViewAtIndex(i, ListView.Contain);
        const row = list.itemAtIndex(i);
        if (row !== null)
            list.contentY = span(list.contentY, list.height, list.contentHeight, list.originY, row.y, row.y + row.height, ahead);
    }
}
