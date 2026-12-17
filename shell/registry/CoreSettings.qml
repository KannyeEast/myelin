pragma Singleton

import QtQuick
import Quickshell

// The core's settings keys (the island, its look, the bar, the dock, peeks
// and the services that are not modules yet), one Key each: its default, the
// values it takes and its docs.
// Settings joins them with the modules' keys (ModuleSpec.settings); their
// order is the order of `Settings.defaults` and of the README's key
// reference, which is generated from the docs (nix/settings-check/docs.py).
// A doc is Markdown and starts after "`key`: " in that reference.
// Imports only QtQuick and Quickshell (and this folder): the Nix build's
// settings check runs Settings with only the registry beside it.
Singleton {
    id: root

    // The settings page's groups for the core's keys, in its order: { title,
    // icon (an Icons name), words (the first words of the keys it holds) }.
    // { modules: true } is where the modules' groups go, one per module (its
    // keys and its bar parts' bar.<part> keys) in the dock's order. Every
    // first word of a core key is in one group.
    readonly property var groups: [
        {
            title: "Island",
            icon: "settings",
            words: ["island"]
        },
        {
            title: "Bar",
            icon: "ellipsis",
            words: ["bar", "workspaces", "clock", "battery"]
        },
        {
            title: "Dock",
            icon: "layoutGrid",
            words: ["dock"]
        },
        {
            title: "Peeks",
            icon: "bell",
            words: ["peek"]
        },
        {
            title: "Look",
            icon: "sun",
            words: ["theme", "palette", "fonts"]
        },
        {
            modules: true
        },
        {
            title: "Settings",
            icon: "settings",
            words: ["settings"]
        },
        {
            title: "Lock and idle",
            icon: "lock",
            words: ["lock", "idle"]
        }
    ]

    readonly property list<Key> keys: [
        Key {
            key: "palette.background"
            value: "#0c0c12"
            color: true
            label: "Background"
            doc: "panels, the rest and side notches, text on an accent fill, the lock screen."
        },
        Key {
            key: "palette.surface"
            value: "#1c1e27"
            color: true
            label: "Surface"
            doc: "the bar, peeks and dock, the inside of the lock screen's ring."
        },
        Key {
            key: "palette.selection"
            value: "#323947"
            color: true
            label: "Selection"
            doc: "row highlight and hover."
        },
        Key {
            key: "palette.muted"
            value: "#3f4757"
            color: true
            label: "Muted"
            doc: "borders, the lock screen's ring."
        },
        Key {
            key: "palette.text"
            value: "#a5b6cf"
            color: true
            label: "Text"
            doc: "secondary text and icons, hints (at 70 %)."
        },
        Key {
            key: "palette.textBright"
            value: "#e6e8ee"
            color: true
            label: "Bright text"
            doc: "main text; buttons, tracks, separators and idle dots as see-through overlays."
        },
        Key {
            key: "palette.accent"
            value: "#8aa2ff"
            color: true
            label: "Accent"
            doc: "accent."
        },
        Key {
            key: "palette.urgent"
            value: "#ff6b7a"
            color: true
            label: "Urgent"
            doc: "something down or failed."
        },
        Key {
            key: "palette.green"
            value: "#95d3af"
            color: true
            label: "Green"
            doc: "success, charging."
        },
        Key {
            key: "palette.yellow"
            value: "#f1d8a5"
            color: true
            label: "Yellow"
            doc: "warnings."
        },
        Key {
            key: "palette.magenta"
            value: "#c79bf0"
            color: true
            label: "Magenta"
            doc: "not used by the shell yet."
        },
        Key {
            key: "palette.cyan"
            value: "#98d3ee"
            color: true
            label: "Cyan"
            doc: "not used by the shell yet."
        },
        Key {
            key: "fonts.ui"
            value: "Adwaita Sans"
            label: "Font"
            doc: "the island's font, for all its text but code, commands and keys."
        },
        Key {
            key: "fonts.mono"
            value: "Adwaita Mono"
            label: "Monospace font"
            doc: "the font of code, commands and keys: the launcher's command and calculator rows, key hints."
        },
        Key {
            key: "fonts.size"
            value: 12
            min: 8
            max: 24
            integer: true
            unit: "px"
            label: "Font size"
            doc: "the island's font size in px (whole, 8 to 24) before `island.scale`, also its unit: "
                + "everything that holds text grows with it (the bar's and rows' heights, dock items, panel "
                + "widths, peeks); secondary text is 1 px smaller, small labels and key hints 2 px (then "
                + "both scaled), and so does the lock screen. The side notches keep their own sizes."
        },
        Key {
            key: "theme.source"
            value: "gnome"
            oneOf: ["gnome", "palette"]
            label: "Colours from"
            doc: "where the colour set comes from: `\"gnome\"` (libadwaita's colours in GNOME's light or "
                + "dark style with GNOME's accent colour, followed live, see \"Colours from GNOME\"; "
                + "Adwaita's popover shadow, darker, with a 1 px dark outline) or `\"palette\"` (the "
                + "`palette.*` keys; the classic shadow, softer, without the outline)."
        },
        Key {
            key: "theme.mode"
            value: "auto"
            oneOf: ["auto", "dark", "light"]
            label: "Style"
            doc: "`\"auto\"` (GNOME's `color-scheme`), `\"dark\"` or `\"light\"`: GNOME's light or dark "
                + "style whatever GNOME says. With `\"palette\"` it has no effect (the palette's own "
                + "colours) and a value other than `\"auto\"` gets a warning."
        },
        Key {
            key: "theme.labels"
            value: "heading"
            oneOf: ["heading", "caps"]
            label: "Section labels"
            doc: "section labels (Apps, Pinned, Other displays, ...): `\"heading\"`, a bold heading in sentence "
                + "case at the text size, or `\"caps\"`, small, upper case and letter-spaced in the muted "
                + "text colour."
        },
        Key {
            key: "island.output"
            value: ""
            label: "Main monitor"
            doc: "the monitor that carries the island, by output name (e.g. `DP-1`) or a part of the model "
                + "name. Empty: the largest monitor."
        },
        Key {
            key: "island.hover.open"
            value: true
            label: "Open on hover"
            doc: "the pointer at the top edge opens the bar; `false`: it can't (keybinds, IPC and peeks "
                + "only)."
        },
        Key {
            key: "island.hover.delay"
            value: 120
            min: 0
            integer: true
            unit: "ms"
            label: "Hover delay"
            doc: "ms the pointer rests on the notch before the bar opens (a whole number, 0 or more)."
        },
        Key {
            key: "island.hover.leave"
            value: 350
            min: 0
            integer: true
            unit: "ms"
            label: "Hover close delay"
            doc: "ms after the pointer left a hover-opened bar until it closes (a whole number, 0 or more)."
        },
        Key {
            key: "island.closeDelay"
            value: 3000
            step: 100
            min: 0
            unit: "ms"
            label: "Close delay"
            doc: "ms after the pointer left a pinned state until it closes; `0`: a pinned state never "
                + "closes on leave (Escape, a click outside or its action done close it)."
        },
        Key {
            key: "island.separator"
            value: "hairline"
            oneOf: ["hairline", "groove", "auto"]
            label: "Separator"
            doc: "the line between the bar and the dock: `\"hairline\"` (one faded line), `\"groove\"` (a "
                + "dark line over a light one) or `\"auto\"` (the groove on a dark surface, the hairline on "
                + "a light one)."
        },
        Key {
            key: "island.shadow"
            value: true
            label: "Shadow"
            doc: "the drop shadow under the island (its look follows `theme.source`); `false`: none."
        },
        Key {
            key: "island.opacity"
            value: 0.97
            step: 0.01
            min: 0.8
            max: 1
            label: "Opacity"
            doc: "how opaque the bar, the dock and peeks are, 0.8 to 1; panels are 0.01 less."
        },
        Key {
            key: "island.radius"
            value: 1
            step: 0.1
            min: 0
            max: 1.5
            label: "Corner radius"
            doc: "multiplies every corner radius of the island, 0 to 1.5; 0 is square."
        },
        Key {
            key: "island.scale"
            value: 1.15
            step: 0.05
            min: 0.8
            max: 1.5
            label: "Scale"
            doc: "multiplies every size of the island, 0.8 to 1.5, on top of the output's own scale: "
                + "heights, widths, gaps, icons, radii, the shadow and the font size (`fonts.size` 12 at "
                + "1.15 is 14 px text). `1` is the design's size. The limits that are parts of the output "
                + "(the bar's 60 % of its width, a panel's 55 % of its height, a peek's 40 %) stay as they "
                + "are, and so do the side monitors' notch and the rest notch (apart from its edge fillets, "
                + "which peeks share). The lock screen scales with it too (its sizes are font units)."
        },
        Key {
            key: "island.motion"
            value: "full"
            oneOf: ["full", "reduced", "off"]
            label: "Motion"
            doc: "how the island moves. `\"full\"`: the shape morphs (open 200 ms, close 150 ms, panel to "
                + "panel 180 ms, peeks 180 ms in) and content fades in during the morph, rising 4 px or "
                + "sliding 12 px (times `island.scale`) towards the new dock icon; `\"reduced\"`: the shape "
                + "jumps, content still fades, nothing rises, slides or pulses, text too long for its room "
                + "(the media title) doesn't scroll, and the bar has no synth; `\"off\"`: nothing "
                + "animates, states switch in one frame (no synth or scrolling either)."
        },
        Key {
            key: "island.speed"
            value: 1
            step: 0.1
            min: 0.5
            max: 2
            label: "Speed"
            doc: "divides every duration of the island's motion, 0.5 to 2: `2` is twice as fast, `0.5` "
                + "half as fast (the design calls it a multiplier; a speed that slows down when raised "
                + "reads backwards)."
        },
        Key {
            key: "island.fullscreen.hide"
            value: true
            label: "Hide over fullscreen"
            doc: "a fullscreen window hides the rest notch on its monitor (and a side monitor's notch)."
        },
        Key {
            key: "peek.hold.level"
            value: 1200
            step: 100
            min: 0
            unit: "ms"
            label: "Level peek time"
            doc: "ms a volume, brightness or keyboard light peek stays after the last key; 0: until "
                + "clicked or dismissed. A notification's peek takes its time from `notifications.timeout`."
        },
        Key {
            key: "peek.hold.status"
            value: 1500
            step: 100
            min: 0
            unit: "ms"
            label: "Status peek time"
            doc: "ms a status peek (output or keyboard layout switched) stays; 0: until clicked or dismissed. "
                + "The idle countdown stays until the dim lifts, whatever this is."
        },
        Key {
            key: "peek.level"
            value: true
            label: "Level peeks"
            doc: "volume, brightness and keyboard light keys peek."
        },
        Key {
            key: "peek.status"
            value: true
            label: "Status peeks"
            doc: "the default output switching to another device and the keyboard layout switching peek, and "
                + "the idle dim counts down to the lock in a peek (see Peeks)."
        },
        Key {
            key: "peek.notifications"
            value: true
            label: "Notification peeks"
            doc: "notifications peek; `false`: they only go to the history (critical ones still peek)."
        },
        Key {
            key: "peek.fullscreen"
            value: "quiet"
            oneOf: ["quiet", "all", "none"]
            label: "Over fullscreen"
            doc: "what peeks while a fullscreen window covers the island's monitor: `\"quiet\"` (keys, "
                + "critical notifications and pairing requests), `\"all\"` (also the other notifications "
                + "but low ones, and status changes) or `\"none\"`. The notifications held back wait (see "
                + "`peek.fullscreenWait`), a pairing request until the window is gone; keys and "
                + "status changes held back are dropped."
        },
        Key {
            key: "peek.fullscreenWait"
            value: 300
            min: 0
            integer: true
            unit: "s"
            step: 30
            label: "Wait after fullscreen"
            doc: "s; a notification held back by a fullscreen window peeks once the window is gone only if "
                + "it came within this long, else it stays in the history only. `0`: none peeks afterwards."
        },
        Key {
            key: "peek.whileOpen"
            value: "history"
            oneOf: ["history", "after"]
            label: "While open"
            doc: "a notification that comes while the bar or a panel is open: `\"history\"` (it goes to "
                + "the history; critical ones still peek after) or `\"after\"` (it peeks once the island is "
                + "back at rest)."
        },
        Key {
            key: "peek.collapse"
            value: 3
            min: 0
            integer: true
            label: "Collapse after"
            doc: "more non-critical notifications waiting than this collapse into one summary peek (\"4 "
                + "new · Signal, Thunderbird\"); `0`: never."
        },
        Key {
            key: "peek.click"
            value: "action"
            oneOf: ["action", "panel"]
            label: "Click"
            doc: "a click on a notification peek: `\"action\"` runs its default action (else its first; "
                + "without actions it opens what `notifications.clickOpens` names), `\"panel\"` opens that "
                + "state (the notifications view unless a rule names another)."
        },
        // The zones' defaults: the parts of registry/BarParts.qml in each
        // zone, the modules' too
        Key {
            key: "bar.left"
            value: BarParts.zoneDefault("left")
            among: "barParts"
            label: "Left"
            doc: "the parts in the bar's left zone, in order: `workspaces`, `clock`, `layout`, `battery`, "
                + "and the parts modules bring (one takes no room while its module is off). A list may be "
                + "empty and may name a part twice; an unknown name is left out."
        },
        Key {
            key: "bar.center"
            value: BarParts.zoneDefault("center")
            among: "barParts"
            label: "Centre"
            doc: "the parts in the bar's centre zone (in the middle of the bar), in order; the same parts "
                + "and rules as `bar.left`."
        },
        Key {
            key: "bar.right"
            value: BarParts.zoneDefault("right")
            among: "barParts"
            label: "Right"
            doc: "the parts in the bar's right zone, in order; the same parts and rules as `bar.left`."
        },
        Key {
            key: "bar.synth"
            value: true
            label: "Synth"
            doc: "the synth, columns of up to four dots rising from the bar's bottom edge across its free "
                + "space, following the spectrum of what plays (cava, at most 30 frames a second). The left "
                + "channel sits left of the centre and the right one right of it, each with its low end "
                + "next to the centre; a soft mask fades the dots out before every zone and the clock (or "
                + "the caption while one shows), following their widths as they change. Drawn only while "
                + "audio plays: it fades in over 400 ms when sound starts and out over 1200 ms once its "
                + "levels fall silent; only with `island.motion` `\"full\"`. `false` hides it and cava "
                + "doesn't run."
        },
        Key {
            key: "bar.caption"
            value: true
            label: "Caption"
            doc: "the caption slot: hovering a dock icon, a workspace dot, the clock, the keyboard layout, "
                + "the battery, the mic glyph, a tray item, `+n` or a media title cut short "
                + "names it in the bar's centre in place of the clock "
                + "(with full `island.motion` the two cross-fade); `false` keeps the clock."
        },
        Key {
            key: "bar.battery"
            value: "auto"
            oneOf: ["auto", "always", "off"]
            label: "Battery"
            doc: "`\"auto\"`: the battery only on a laptop; `\"always\"`: also another power source UPower "
                + "reports (a UPS on a desktop), hidden only when there is none; `\"off\"`: never. The power "
                + "panel's battery line shows the same battery, also with `\"off\"`."
        },
        Key {
            key: "bar.layout"
            value: "auto"
            oneOf: ["auto", "off"]
            label: "Keyboard layout"
            doc: "the keyboard layout's short name (`EN`, from xkeyboard-config's indicator for the layout "
                + "niri names; Hyprland's layout code, `US`): `\"auto\"`: only with more than one layout; "
                + "`\"off\"`: never."
        },
        Key {
            key: "workspaces.empty"
            value: true
            label: "Empty workspaces"
            doc: "dots (on the bar, the rest notch and the side strips) also for workspaces without a "
                + "window; `false`: only the ones with windows, and the active one."
        },
        Key {
            key: "clock.time"
            value: "HH:mm"
            pattern: /./
            hint: "a Qt time format (e.g. HH:mm)"
            label: "Time format"
            doc: "a Qt date format for the time (as `Qt.formatDateTime` takes it, not empty), for the bar "
                + "and the lock screen, e.g. `\"h:mm AP\"`; text in single quotes stays as it is. A format "
                + "with seconds (`s`) makes the clock tick every second."
        },
        Key {
            key: "clock.date"
            value: "ddd d MMM"
            pattern: /./
            hint: "a Qt date format (e.g. ddd d MMM)"
            label: "Date format"
            doc: "a Qt date format for the date (as `Qt.formatDateTime` takes it, not empty), for the bar "
                + "and under the lock screen's clock with `lock.input` `\"ring\"`, e.g. `\"dddd d MMMM\"`; text "
                + "in single quotes stays as it is. A format with seconds (`s`) makes the clock tick every second."
        },
        Key {
            key: "clock.bar"
            value: "{time} · {date}"
            label: "Bar clock"
            doc: "the bar's clock text; `{time}` and `{date}` stand for the two formats above."
        },
        Key {
            key: "dock.sections"
            value: []
            element: "object"
            among: "views"
            field: "items"
            each: s => {
                for (const k of Object.keys(s)) {
                    if (!["name", "items"].includes(k))
                        return `unknown key ${k}`;
                }
                if (typeof s.name !== "string")
                    return "needs name, a string";
                if (!Array.isArray(s.items) || s.items.some(id => typeof id !== "string"))
                    return "needs items, a list of view names";
                return "";
            }
            whole: v => {
                const seen = [];
                for (const s of v) {
                    for (const id of s.items) {
                        if (seen.includes(id))
                            return `lists ${id} twice`;
                        seen.push(id);
                    }
                }
                return "";
            }
            label: "Sections"
            doc: "the dock's icons in sections, in order, with a divider between two sections: a list of "
                + "`{ \"name\": \"...\", \"items\": [...] }`. A name is a label only (never shown); items "
                + "are view names (`island views` lists them, the core's views and the modules' panels), "
                + "each in one section at most. A state that is off has no icon whatever this says, and a "
                + "section left without icons drops with its divider. Empty (the default): the "
                + "registry's groups, each view in its group at its `order`: find (`launcher`, "
                + "`clipboard`), connect (`network`, `vpn`, `server`), listen (`sound`, `media`), look "
                + "(`display`, `wallpaper`), system (`notifications`, `settings`, `power`). An unknown name is left out; "
                + "an unknown "
                + "key or a name listed twice drops the list to the layers below. The design writes the "
                + "sections as the `dock` object itself (`\"dock\": { \"find\": [...] }`); here they are a "
                + "list under `dock.sections`, because a list keeps its order through the settings layers "
                + "and Nix, and `dock` keeps room for other keys.\n"
                + "```json\n"
                + "\"dock\": { \"sections\": [\n"
                + "  { \"name\": \"find\", \"items\": [\"launcher\", \"clipboard\"] },\n"
                + "  { \"name\": \"listen\", \"items\": [\"sound\", \"media\"] },\n"
                + "  { \"name\": \"system\", \"items\": [\"power\"] }\n"
                + "] }\n"
                + "```"
        },
        Key {
            key: "dock.badges"
            value: true
            label: "Badges"
            doc: "the count of unseen notifications on the dock's bell (99+ at most); `false` hides it."
        },
        Key {
            key: "dock.media"
            value: "always"
            oneOf: ["always", "auto"]
            label: "Media icon"
            doc: "the media icon: `\"always\"`, or `\"auto\"`: only while a player exists. The media state "
                + "still opens by keybind or IPC without one, and the open panel keeps its icon."
        },
        Key {
            key: "battery.low"
            value: 15
            step: 1
            min: 0
            max: 100
            integer: true
            unit: "%"
            label: "Low battery"
            doc: "below this charge in percent (a whole number, 0 to 100) on battery, the bar's battery and the power panel's percent turn red, "
                + "and for a laptop battery a critical notification from \"Battery\" says so once per "
                + "discharge (again after the charger was plugged in; with the notifications module only). "
                + "Muting the app `Battery` keeps it from peeking."
        },
        Key {
            key: "lock.background"
            value: "color"
            oneOf: ["color", "wallpaper"]
            label: "Background"
            doc: "`\"color\"` (the theme's ground colour) or `\"wallpaper\"` (the wallpaper of each "
                + "monitor, dimmed, while the wallpaper module is on, else the ground colour; it loads after "
                + "the first frame)."
        },
        Key {
            key: "lock.input"
            value: "field"
            oneOf: ["field", "ring"]
            label: "Input"
            doc: "`\"field\"`: GNOME's login layout: the clock at rest, any key brings up your picture, name "
                + "and the password field. `\"ring\"`: the classic ring under the clock, with a lock glyph in it."
        },
        Key {
            key: "lock.clock"
            value: true
            label: "Clock"
            doc: "the clock and date, at rest and above the field or the ring; `false` goes straight to the "
                + "prompt."
        },
        Key {
            key: "lock.beforeSleep"
            value: true
            label: "Lock before sleep"
            doc: "lock before the system sleeps (see Lock)."
        },
        Key {
            key: "lock.logindUnlock"
            value: true
            label: "Unlock from logind"
            doc: "logind's Unlock (`loginctl unlock-session(s)`) unlocks."
        },
        Key {
            key: "lock.pam.directory"
            value: ""
            pattern: /^(\/.*)?$/
            hint: "an absolute path or \"\""
            label: "PAM folder"
            doc: "where the PAM service file is, an absolute path; `\"\"` is `/etc/pam.d`."
            advanced: true
        },
        Key {
            key: "lock.pam.service"
            value: "myelin"
            pattern: /^[^\/]+$/
            hint: "a file name"
            label: "PAM service"
            doc: "the PAM service's file name. A missing file falls back to `/etc/pam.d/<service>`, then "
                + "to the package's own `pam/myelin`."
            advanced: true
        },
        // Seconds; IdleMonitor turns them into ms in an int (below 2^31), as for every idle stage
        Key {
            key: "idle.lock"
            value: 900
            min: 0
            max: 2000000
            integer: true
            unit: "s"
            label: "Lock after"
            doc: "seconds without input until the screen locks (a whole number; 0: off)."
        },
        Key {
            key: "idle.monitorsOff"
            value: 1200
            min: 0
            max: 2000000
            integer: true
            unit: "s"
            label: "Monitors off after"
            doc: "seconds without input until the monitors go off (a whole number; 0: off)."
        },
        Key {
            key: "idle.dim"
            value: 0
            min: 0
            max: 2000000
            integer: true
            unit: "s"
            label: "Dim before the lock"
            doc: "seconds before `idle.lock` that the screens dim (0: off; needs `idle.lock`)."
        },
        Key {
            key: "idle.dimOpacity"
            value: 0.6
            step: 0.05
            min: 0
            max: 1
            label: "Dim"
            doc: "how dark the dim gets (0 to 1)."
        },
        Key {
            key: "idle.suspend"
            value: 0
            min: 0
            max: 2000000
            integer: true
            unit: "s"
            label: "Suspend after"
            doc: "seconds without input until the system suspends (a whole number; 0: off)."
        },
        Key {
            key: "idle.inhibitWhenPlaying"
            value: false
            label: "Media holds it off"
            doc: "a playing media player holds the idle stages off, while the media module is on (`media.enable`)."
        },
        Key {
            key: "settings.enable"
            value: true
            fileOnly: true
            label: "Settings"
            doc: "the Settings panel and its dock icon. The page's changes (overrides.json) still apply while "
                + "it is off."
        },
        Key {
            key: "settings.overrides"
            value: true
            fileOnly: true
            label: "Page changes"
            doc: "the settings page's changes, kept in `$XDG_STATE_HOME/myelin/overrides.json` (else "
                + "`~/.local/state/myelin/`), apply over the settings files. `false` ignores overrides.json "
                + "(what the files declare is what runs) and makes the page read-only."
        }
    ]
}
