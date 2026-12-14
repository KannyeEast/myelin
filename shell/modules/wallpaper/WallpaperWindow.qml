pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland

import qs.services

// The wallpaper of one monitor: a background layer surface over the whole
// output (namespace "myelin-wallpaper") that takes no input and no keyboard,
// in wallpaper.color, with the image Wallpapers names for this output on top.
// Not part of the island: it lives on every monitor, below all windows.
//
// - A new image loads in the hidden one of two Images and crossfades in once
//   it is ready (wallpaper.transition ms; none for the window's first image);
//   then the old one is emptied, so a monitor holds one full-size image.
// - fill, fit and stretch decode at the window's size in device pixels (an 8K
//   file is not decoded at full size); center and tile need the native size.
// - An image that fails to load (gone, broken, over Qt's 256 MB image limit)
//   gets one warning per path. The image shown stays; with none shown yet the
//   window tries wallpaper.default, then shows only the colour.
// qmllint disable uncreatable-type
PanelWindow {
    // qmllint enable uncreatable-type
    id: root

    readonly property var config: Settings.wallpaper
    // qmllint disable missing-property
    readonly property string output: screen ? screen.name : ""
    // qmllint enable missing-property

    // The path to show (preview included), and the one after it on a first load
    readonly property string wanted: Wallpapers.shownFor(output)
    readonly property string fallback: Wallpapers.expand(config.default)
    readonly property bool sized: width > 0 && height > 0

    // The Image showing (null: none yet) and its path; the path loading into
    // the other one
    property Image front: null
    property string shown: ""
    property string loading: ""
    readonly property Image back: front === one ? two : one
    // During a crossfade: the Image fading out
    property Image leaving: null

    readonly property bool scaled: ["fill", "fit", "stretch"].includes(config.fit)
    readonly property int fill: ({
            fill: Image.PreserveAspectCrop,
            fit: Image.PreserveAspectFit,
            stretch: Image.Stretch,
            center: Image.Pad,
            tile: Image.Tile
        })[config.fit] ?? Image.PreserveAspectCrop

    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true
    color: config.color

    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "myelin-wallpaper"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    // No input: clicks reach the desktop as before
    mask: Region {}

    // What to show now: the wanted path, else the default
    function update(): void {
        if (!sized)
            return;
        load(wanted !== "" ? wanted : fallback);
    }

    function load(p: string): void {
        if (p === "") {
            endFade();
            loading = "";
            back.source = "";
            if (front)
                front.source = "";
            front = null;
            shown = "";
            return;
        }
        // Back to the image showing: a load meanwhile is dropped
        if (p === shown) {
            loading = "";
            back.source = "";
            return;
        }
        if (p === loading)
            return;
        endFade();
        loading = p;
        back.opacity = 0;
        back.z = 1;
        if (front)
            front.z = 0;
        back.source = Wallpapers.url(p);
    }

    // The back Image finished loading `loading`
    function loaded(ok: bool): void {
        const p = loading;
        loading = "";
        if (!ok) {
            back.source = "";
            Wallpapers.warnOnce(p, `can't load ${p}`);
            if (front === null && p !== fallback)
                load(fallback);
            return;
        }
        const old = front;
        front = back;
        shown = p;
        if (old === null || config.transition === 0) {
            front.opacity = 1;
            if (old)
                old.source = "";
            return;
        }
        leaving = old;
        fade.target = front;
        fade.duration = config.transition;
        fade.restart();
    }

    // A running crossfade jumps to its end
    function endFade(): void {
        if (!leaving)
            return;
        fade.stop();
        front.opacity = 1;
        leaving.source = "";
        leaving = null;
    }

    onWantedChanged: update()
    onFallbackChanged: if (front === null)
        update()
    onSizedChanged: update()

    NumberAnimation {
        id: fade

        property: "opacity"
        from: 0
        to: 1
        easing.type: Easing.InOutQuad
        onFinished: root.endFade()
    }

    component Wall: Image {
        id: wall

        anchors.fill: parent
        opacity: 0
        asynchronous: true
        // Full-size images aren't kept in Qt's cache: one per monitor at most
        cache: false
        // A new sourceSize (size or scale change) reloads; the old pixels stay meanwhile
        retainWhileLoading: true
        fillMode: root.fill
        sourceSize: root.scaled ? Qt.size(root.width * root.devicePixelRatio, root.height * root.devicePixelRatio) : undefined
        onStatusChanged: {
            if (wall !== root.back || root.loading === "")
                return;
            if (status === Image.Ready)
                root.loaded(true);
            else if (status === Image.Error)
                root.loaded(false);
        }
    }

    Wall {
        id: one
    }

    Wall {
        id: two
    }
}
