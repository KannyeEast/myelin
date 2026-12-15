// Wallpaper: the shell draws the wallpaper on every monitor (a background
// layer surface each), with a picker panel over the images of
// wallpaper.folder, the `wallpaper` IPC target, rotation and the picks kept
// per monitor; the lock screen's wallpaper background comes from it (Bus).
import QtQuick

import qs.registry

ModuleSpec {
    name: "wallpaper"
    deps: ["qt-labs-folderlistmodel", "qtimageformats", "kimageformats"]
    settings: [
        Key {
            key: "wallpaper.enable"
            value: true
            label: "Wallpaper"
            doc: "the shell draws the wallpaper, with its picker and the `wallpaper` IPC target; `false` "
                + "for another wallpaper tool (swww, hyprpaper or similar). See Wallpaper."
        },
        Key {
            id: wallpaperFolder

            key: "wallpaper.folder"
            value: "~/Pictures/Wallpapers"
            pattern: /^(~$|~\/|\/)/
            hint: "an absolute path or ~/…"
            label: "Folder"
            doc: "the picker's folder, an absolute path or `~/…` (`~` is the home folder)."
        },
        Renamed {
            key: "wallpaper.dir"
            to: wallpaperFolder
        },
        Key {
            key: "wallpaper.default"
            value: ""
            label: "Default image"
            doc: "the image shown while nothing has been picked (and when the pick can't be loaded at "
                + "start); `\"\"`: only the colour."
        },
        Key {
            id: wallpaperFill

            key: "wallpaper.fill"
            value: "cover"
            oneOf: ["cover", "contain", "center"]
            label: "Fill"
            doc: "for images of another shape than the monitor: `\"cover\"` (covers it, cropping), "
                + "`\"contain\"` (the whole image, bars in the colour) or `\"center\"` (native size)."
        },
        // Old key: "fit" reads as "contain", "center" stays; "stretch" and
        // "tile" have no new value: ignored with a warning
        Key {
            key: "wallpaper.fit"
            value: "fill"
            oneOf: ["fill", "fit", "stretch", "center", "tile"]
            replacedBy: wallpaperFill.key
            map: old => old === "fit" ? "contain" : old
            doc: "an old key, still read: while it is set (away from `\"fill\"`), it wins over "
                + "`wallpaper.fill` (`\"fit\"` reads as `\"contain\"`), with a warning in the log; "
                + "`\"stretch\"` and `\"tile\"` are ignored (`wallpaper.fill` stays)."
        },
        Key {
            key: "wallpaper.color"
            value: "#000000"
            color: true
            label: "Colour"
            doc: "behind the image, and alone while there is none."
        },
        Key {
            key: "wallpaper.transition"
            value: 400
            min: 0
            max: 5000
            integer: true
            unit: "ms"
            label: "Crossfade"
            doc: "ms of the crossfade to a new image (0 to 5000; 0: at once)."
        },
        Key {
            key: "wallpaper.confirm"
            value: false
            label: "Confirm"
            doc: "`false`: moving in the picker sets the image after a short pause (on All screens every "
                + "monitor's), Enter and Esc close it; `true`: moving only selects, Enter keeps the image and "
                + "Esc puts back the one before (see `wallpaper.preview`)."
        },
        Key {
            key: "wallpaper.preview"
            value: true
            label: "Preview"
            doc: "with `wallpaper.confirm`: the desktop shows the image selected in the picker before Enter; "
                + "`false`: only after it."
        },
        Key {
            key: "wallpaper.openOn"
            value: "all"
            oneOf: ["all", "island"]
            label: "Opens on"
            doc: "where the picker's screen control starts (more than one monitor, `wallpaper.perScreen`): "
                + "`\"all\"` (All screens) or `\"island\"` (the island's monitor)."
        },
        Key {
            key: "wallpaper.rotate"
            value: "off"
            oneOf: ["off", "timed", "login"]
            label: "Change"
            doc: "`\"off\"`, `\"timed\"` (every `interval` minutes) or `\"login\"` (see Wallpaper)."
        },
        // A Timer's interval is an int of ms (max ~35791 min)
        Key {
            key: "wallpaper.interval"
            value: 30
            min: 1
            max: 10080
            unit: "minutes"
            label: "Every"
            doc: "minutes between timed changes (1 to 10080, a week)."
        },
        Key {
            id: wallpaperPerScreen

            key: "wallpaper.perScreen"
            value: true
            label: "Per screen"
            doc: "each monitor its own image, the picker with a screen control for more than one; "
                + "`false` sets every monitor at once (see Wallpaper)."
        },
        Renamed {
            key: "wallpaper.perOutput"
            to: wallpaperPerScreen
        }
    ]
    panels: [
        PanelSpec {
            name: "wallpaper"
            title: "Wallpaper"
            icon: "image"
            group: "look"
            order: 10
            view: Qt.resolvedUrl("WallpaperView.qml")
        }
    ]
}
