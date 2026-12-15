pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets

import qs.island
import qs.services
import qs.theme
import qs.widgets

// Wallpaper picker: a carousel over the images of wallpaper.folder, the selected
// one large in the middle, the previous and next smaller at its sides, its
// name and "n / total" under it. Opens on the image showing (with
// wallpaper.perScreen: the island's monitor's). Left/Right, Up/Down and
// Tab/Shift+Tab move by one, PageUp/PageDown by 5, Home/End to the ends;
// moving wraps around. Enter (or a click on the middle) picks it and closes
// the island; a click on a side moves there; Esc closes without a change.
// With wallpaper.preview the desktop shows the selected image after a short
// pause, and closing without Enter (Esc, a click outside, auto-close, another
// state) goes back. Function now, look in the design pass.
//
// No text field: the keys go to the carousel, which takes the focus inside
// the island's focus scope while the view is active. The pinned island has
// the keyboard already, so the view doesn't ask for it (wantsKeyboard would
// also stop the auto-close).
PanelView {
    id: root

    readonly property var config: Settings.wallpaper
    readonly property var items: Wallpapers.items
    property int selected: 0
    // The selected image's path, so a change in the folder keeps the selection on it
    property string selectedPath: ""

    // Thumbnails are decoded at twice the middle frame's height; one size for
    // all three frames, so moving finds them in Qt's cache
    readonly property int frameHeight: Theme.wallpaperFrameHeight
    readonly property int sideHeight: Theme.wallpaperSideHeight

    function wrap(i: int): int {
        const n = items.length;
        return n === 0 ? 0 : (i % n + n) % n;
    }

    // The image `offset` away from the selected one, or null
    function item(offset: int): var {
        return items.length > 0 ? items[wrap(selected + offset)] : null;
    }

    function select(i: int): void {
        if (items.length === 0)
            return;
        selected = i;
        selectedPath = items[i].path;
        previewTimer.restart();
    }

    // By `delta`, wrapping around
    function move(delta: int): void {
        select(wrap(selected + delta));
    }

    // Sets the selected image and closes
    function pick(): void {
        const it = item(0);
        if (!it)
            return;
        previewTimer.stop();
        // The held preview becomes the picked image, so the desktop doesn't
        // flash back to the old one while the pick is checked and saved
        if (config.preview)
            Wallpapers.preview(it.path, IslandState.output);
        Wallpapers.set(it.path, IslandState.output);
        IslandState.close();
    }

    // The carousel's keys; Escape, Ctrl+Tab (the next panel) and anything
    // else go on to the island
    function press(event: var): bool {
        if (event.modifiers & Qt.ControlModifier && (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab))
            return false;
        const back = event.key === Qt.Key_Left || event.key === Qt.Key_Up || event.key === Qt.Key_Backtab;
        const fwd = event.key === Qt.Key_Right || event.key === Qt.Key_Down || event.key === Qt.Key_Tab;
        if (back || fwd)
            move(back ? -1 : 1);
        else if (event.key === Qt.Key_PageUp || event.key === Qt.Key_PageDown)
            move(event.key === Qt.Key_PageUp ? -5 : 5);
        else if (event.key === Qt.Key_Home)
            select(0);
        else if (event.key === Qt.Key_End)
            select(items.length - 1);
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
            pick();
        else
            return false;
        return true;
    }

    // Every way the view closes ends a preview: Esc, Enter (the pick shows
    // once it loaded), a click outside, the auto-close, another state
    onActiveChanged: {
        if (active) {
            const i = items.findIndex(it => it.path === Wallpapers.pathFor(IslandState.output));
            selected = Math.max(0, i);
            selectedPath = items.length > 0 ? items[selected].path : "";
            carousel.forceActiveFocus();
        } else {
            previewTimer.stop();
            Wallpapers.stopPreview();
        }
    }

    // Files added or removed: the selection stays on its image if it is still there
    onItemsChanged: {
        if (items.length === 0)
            return;
        const i = items.findIndex(it => it.path === selectedPath);
        selected = i >= 0 ? i : Math.min(selected, items.length - 1);
        selectedPath = items[selected].path;
    }

    // The preview follows the selection after a pause, not every key press
    Timer {
        id: previewTimer

        interval: 150
        onTriggered: {
            const it = root.item(0);
            if (root.active && root.config.preview && it)
                Wallpapers.preview(it.path, IslandState.output);
        }
    }

    component Frame: ClippingRectangle {
        id: frame

        required property int offset
        readonly property var image: root.item(offset)
        readonly property bool middle: offset === 0

        Layout.fillWidth: true
        Layout.preferredWidth: middle ? 16 : 10
        Layout.preferredHeight: middle ? root.frameHeight : root.sideHeight
        Layout.alignment: Qt.AlignVCenter
        // A hidden side (too few images) keeps its room but takes no clicks
        enabled: opacity > 0
        radius: Theme.pictureRadius
        color: Theme.hover
        border.width: middle ? Theme.selectedBorder : 0
        border.color: Theme.accentInk

        Image {
            anchors.fill: parent
            source: frame.image ? Wallpapers.url(frame.image.path) : ""
            sourceSize.height: 2 * root.frameHeight
            asynchronous: true
            fillMode: Image.PreserveAspectCrop
        }

        TapHandler {
            onTapped: frame.middle ? root.pick() : root.move(frame.offset)
        }
    }

    Item {
        id: carousel

        Layout.fillWidth: true
        Layout.preferredHeight: root.frameHeight
        visible: root.items.length > 0
        Keys.onPressed: event => {
            event.accepted = root.press(event);
        }

        RowLayout {
            anchors.fill: parent
            spacing: Theme.wallpaperGap

            // Previous: only with three images or more (else it is the next one)
            Frame {
                offset: -1
                opacity: root.items.length > 2 ? 1 : 0
            }
            Frame {
                offset: 0
            }
            Frame {
                offset: 1
                opacity: root.items.length > 1 ? 1 : 0
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: Theme.gapSmall
        Layout.rightMargin: Theme.gapSmall
        visible: root.items.length > 0

        Label {
            Layout.fillWidth: true
            elide: Text.ElideMiddle
            textFormat: Text.PlainText
            text: root.item(0)?.name ?? ""
        }

        Label {
            color: Theme.inkMuted
            font.pixelSize: Theme.smallFontSize
            tabular: true
            text: `${root.selected + 1} / ${root.items.length}`
        }
    }

    Label {
        Layout.fillWidth: true
        Layout.leftMargin: Theme.gapSmall
        visible: root.items.length === 0
        wrapMode: Text.Wrap
        color: Theme.inkMuted
        font.pixelSize: Theme.smallFontSize
        textFormat: Text.PlainText
        text: (Wallpapers.dirExists ? `No images in ${Wallpapers.dir}` : `${Wallpapers.dir} doesn't exist`) + "; the folder is the setting wallpaper.folder"
    }

    Label {
        Layout.leftMargin: Theme.gapSmall
        visible: root.items.length > 0
        color: Theme.inkMuted
        mono: true
        font.pixelSize: Theme.tinyFontSize
        text: "←/→ move · Enter sets · Esc closes"
    }
}
