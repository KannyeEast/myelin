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
            key: "wallpaper.fit"
            value: "fill"
            oneOf: ["fill", "fit", "stretch", "center", "tile"]
            label: "Fit"
            doc: "`\"fill\"` (cover the monitor, cropping), `\"fit\"` (the whole image, bars in the "
                + "colour), `\"stretch\"`, `\"center\"` (native size) or `\"tile\"`."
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
            key: "wallpaper.preview"
            value: false
            label: "Preview"
            doc: "the desktop shows the image selected in the picker before Enter."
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
            key: "wallpaper.perOutput"
            value: false
            label: "Per monitor"
            doc: "each monitor its own image (see Wallpaper)."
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
