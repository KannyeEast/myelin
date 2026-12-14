pragma Singleton

import QtQuick
import Quickshell

// The core's settings keys (the island, its look, the bar, the dock, peeks
// and the services that are not modules yet), one Key each: its default, the
// values it takes, its docs and, for an old key, the key that replaced it.
// Settings joins them with the modules' keys (ModuleSpec.settings); their
// order is the order of `Settings.defaults` and of the README's key
// reference, which is generated from the docs (nix/settings-check/docs.py).
// A doc is Markdown and starts after "`key`: " in that reference.
// Imports only QtQuick and Quickshell (and this folder): the Nix build's
// settings check runs Settings with only the registry beside it.
Singleton {
    id: root

    readonly property list<Key> keys: [
        Key {
            key: "outputs.main"
            value: ""
            label: "Main monitor"
            doc: "the monitor that carries the island, by output name (e.g. `DP-1`) or a part of the model "
                + "name. Empty: the largest monitor."
        },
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
            doc: "warnings (no view uses it yet)."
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
            key: "fonts.uiSize"
            value: 11
            label: "Font size (unused)"
            doc: "not used by the shell yet."
            advanced: true
        },
        Key {
            key: "fonts.mono"
            value: "Adwaita Mono"
            label: "Monospace font"
            doc: "the font of code, commands and keys: the launcher's command and calculator rows, key hints."
        },
        Key {
            key: "fonts.monoSize"
            value: 11
            label: "Monospace size (unused)"
            doc: "not used by the shell yet."
            advanced: true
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
                + "both scaled). The lock screen and the side notches keep their own sizes."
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
            doc: "section labels (Output, Apps, Pinned, ...): `\"heading\"`, a bold heading in sentence "
                + "case at the text size, or `\"caps\"`, small, upper case and letter-spaced in the muted "
                + "text colour."
        },
        Key {
            key: "bluetooth.agent"
            value: true
            label: "Pairing agent"
            doc: "the shell is BlueZ's pairing agent (codes, devices pairing from their side, service "
                + "requests). `false` for a system that runs its own agent (e.g. blueman); without any "
                + "agent only devices that need no code pair. Also off while `network` is left out of "
                + "`island.states` (the prompts live in the network view). See Bluetooth pairing."
        },
        // The views shell/registry/Views.qml turns on with this setting
        Key {
            key: "island.states"
            value: Views.coreIds
            among: "coreViews"
            label: "States"
            doc: "the states that can open (by keybind, IPC, the dock, a peek click); one left out has no "
                + "dock icon and a request to open it gets a warning. Names (the views "
                + "`shell/registry/Views.qml` turns on with this setting): `launcher`, `clipboard`, "
                + "`network`, `sound`, `media`, `wallpaper`, `notifications`, `power`; an unknown name is "
                + "left out. A state turned off while open closes. A click on a peek whose state is off "
                + "opens the peek's own state (sound for volume, brightness and the output, notifications "
                + "for a notification, network for a pairing request), or nothing when that one is off too."
        },
        Key {
            key: "island.hover.open"
            value: true
            label: "Open on hover"
            doc: "the pointer at the top edge opens the bar; `false`: it can't (keybinds, IPC and peeks "
                + "only)."
        },
        Key {
            key: "island.hover.openDelay"
            value: 120
            min: 0
            integer: true
            unit: "ms"
            label: "Hover delay"
            doc: "ms the pointer rests on the notch before the bar opens (a whole number, 0 or more)."
        },
        Key {
            key: "island.hover.closeDelay"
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
            min: 0
            unit: "ms"
            label: "Close delay"
            doc: "ms after the pointer left a pinned state until it closes; `0`: a pinned state never "
                + "closes on leave (Escape, a click outside or its action done close it)."
        },
        Key {
            key: "island.restoreFocus"
            value: true
            label: "Give the focus back"
            doc: "a keybind on another monitor moved the focus to the island's; when the island closes, "
                + "the focus goes back to that monitor's window. `false`: it stays on the island's monitor."
        },
        // Old keys: ms the volume, brightness or keyboard light peek stays; -1 = not set. Each
        // stands for its kind's share of peek.hold.level only: its reader asks Settings.resolved()
        Key {
            key: "island.peek.volume"
            value: -1
            min: -1
            replacedBy: "peek.hold.level"
            resolve: old => old
            doc: "an old key, still read: while it is set (ms, not `-1`), it wins over `peek.hold.level` "
                + "for the volume peek, with a warning in the log."
        },
        Key {
            key: "island.peek.brightness"
            value: -1
            min: -1
            replacedBy: "peek.hold.level"
            resolve: old => old
            doc: "an old key, still read: while it is set (ms, not `-1`), it wins over `peek.hold.level` "
                + "for the brightness peek, with a warning in the log."
        },
        Key {
            key: "island.peek.keyboard"
            value: -1
            min: -1
            replacedBy: "peek.hold.level"
            resolve: old => old
            doc: "an old key, still read: while it is set (ms, not `-1`), it wins over `peek.hold.level` "
                + "for the keyboard light peek, with a warning in the log."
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
            min: 0.8
            max: 1
            label: "Opacity"
            doc: "how opaque the bar, the dock and peeks are, 0.8 to 1; panels are 0.01 less."
        },
        Key {
            key: "island.radius"
            value: 1
            min: 0
            max: 1.5
            label: "Corner radius"
            doc: "multiplies every corner radius of the island, 0 to 1.5; 0 is square."
        },
        Key {
            key: "island.scale"
            value: 1.15
            min: 0.8
            max: 1.5
            label: "Scale"
            doc: "multiplies every size of the island, 0.8 to 1.5, on top of the output's own scale: "
                + "heights, widths, gaps, icons, radii, the shadow and the font size (`fonts.size` 12 at "
                + "1.15 is 14 px text). `1` is the design's size. The limits that are parts of the output "
                + "(the bar's 60 % of its width, a panel's 55 % of its height, a peek's 40 %) stay as they "
                + "are, and so do the lock screen, the side monitors' notch and the rest notch (apart from "
                + "its edge fillets, which peeks share)."
        },
        Key {
            key: "island.motion"
            value: "full"
            oneOf: ["full", "reduced", "off"]
            label: "Motion"
            doc: "how the island moves. `\"full\"`: the shape morphs (open 200 ms, close 150 ms, panel to "
                + "panel 180 ms, peeks 180 ms in) and content fades in during the morph, rising 4 px or "
                + "sliding 12 px (times `island.scale`) towards the new dock icon; `\"reduced\"`: the shape "
                + "jumps, content still fades, nothing rises, slides or pulses, and the bar has no synth; "
                + "`\"off\"`: nothing animates, states switch in one frame (no synth either)."
        },
        Key {
            key: "island.speed"
            value: 1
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
        // Old key: "" = not set; "show" reads as "all", "wait" as peek.fullscreen's default
        Key {
            key: "island.fullscreen.notifications"
            value: ""
            oneOf: ["", "wait", "show"]
            replacedBy: "peek.fullscreen"
            map: old => old === "show" ? "all" : peekFullscreen.value
            doc: "an old key, still read: while it is set, it wins over `peek.fullscreen` (`\"show\"` "
                + "reads as `\"all\"`, `\"wait\"` as `\"quiet\"`), with a warning in the log."
        },
        Key {
            key: "peek.hold.level"
            value: 1200
            min: 0
            unit: "ms"
            label: "Level peek time"
            doc: "ms a volume, brightness or keyboard light peek stays after the last key; 0: until "
                + "clicked or dismissed. A notification's peek takes its time from `notifications.timeout`."
        },
        Key {
            key: "peek.hold.status"
            value: 1500
            min: 0
            unit: "ms"
            label: "Status peek time"
            doc: "ms a status peek (output or keyboard layout switched) stays; 0: until clicked or dismissed."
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
            doc: "the default output switching to another device and the keyboard layout switching peek "
                + "(see Peeks)."
        },
        Key {
            key: "peek.notifications"
            value: true
            label: "Notification peeks"
            doc: "notifications peek; `false`: they only go to the history (critical ones still peek)."
        },
        Key {
            id: peekFullscreen

            key: "peek.fullscreen"
            value: "quiet"
            oneOf: ["quiet", "all", "none"]
            label: "Over fullscreen"
            doc: "what peeks while a fullscreen window covers the island's monitor: `\"quiet\"` (keys and "
                + "critical notifications), `\"all\"` (also the other notifications but low ones, and "
                + "status changes) or `\"none\"`. A pairing request always peeks. The notifications held "
                + "back wait (see `peek.fullscreenWait`); keys and status changes held back are dropped."
        },
        Key {
            key: "peek.fullscreenWait"
            value: 300
            min: 0
            unit: "s"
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
        Key {
            key: "bar.left"
            value: ["workspaces"]
            among: "barParts"
            label: "Left"
            doc: "the parts in the bar's left zone, in order: `workspaces`, `clock`, `layout`, `tray`, "
                + "`battery`. A list may be empty and may name a part twice; an unknown name is left out."
        },
        Key {
            key: "bar.center"
            value: ["clock"]
            among: "barParts"
            label: "Centre"
            doc: "the parts in the bar's centre zone (in the middle of the bar), in order; the same parts "
                + "and rules as `bar.left`."
        },
        Key {
            key: "bar.right"
            value: ["layout", "tray", "battery"]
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
                + "the battery, a tray item or `+n` names it in the bar's centre in place of the clock "
                + "(with full `island.motion` the two cross-fade); `false` keeps the clock."
        },
        Key {
            key: "bar.battery"
            value: "auto"
            oneOf: ["auto", "always", "off"]
            label: "Battery"
            doc: "`\"auto\"`: the battery only on a laptop; `\"always\"`: also another power source UPower "
                + "reports (a UPS on a desktop), hidden only when there is none; `\"off\"`: never."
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
            key: "bar.tray.tint"
            value: "accent"
            oneOf: ["accent", "mono", "color"]
            label: "Tray icons"
            doc: "`\"accent\"` draws the tray icons in the accent colour, `\"mono\"` in the dim text "
                + "colour (both: their own colours under the pointer and while an item asks for attention; "
                + "drawn by a shader, so the software renderer shows them in colour); `\"color\"` always in "
                + "their own colours."
        },
        Key {
            key: "bar.tray.max"
            value: 6
            min: 0
            integer: true
            label: "Tray icons on the bar"
            doc: "most tray icons on the bar (a whole number); the others fold into `+n`. `0`: no count "
                + "limit, they fold only when the bar would pass 60 % of the output."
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
                + "and the lock screen, e.g. `\"dddd d MMMM\"`; text in single quotes stays as it is. A "
                + "format with seconds (`s`) makes the clock tick every second."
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
                + "are view names (every view of `shell/registry/Views.qml`: `launcher`, `clipboard`, "
                + "`network`, `vpn`, `server`, `sound`, `media`, `wallpaper`, `notifications`, `power`, "
                + "`tray`), each in one section at most. A state that is off has no icon whatever this "
                + "says, and a section left without icons drops with its divider. Empty (the default): the "
                + "registry's groups, find (`launcher`, `clipboard`), connect (`network`, `vpn`, `server`), "
                + "listen (`sound`, `media`), look (`wallpaper`), system (`notifications`, `power`). An "
                + "unknown name is left out; an unknown key or a name listed twice drops the list to the "
                + "layers below. The design writes the sections as the `dock` object itself (`\"dock\": { "
                + "\"find\": [...] }`); here they are a list under `dock.sections`, because a list keeps "
                + "its order through the settings layers and Nix, and `dock` keeps room for other keys.\n"
                + "```json\n"
                + "\"dock\": { \"sections\": [\n"
                + "  { \"name\": \"find\", \"items\": [\"launcher\", \"clipboard\"] },\n"
                + "  { \"name\": \"listen\", \"items\": [\"sound\", \"media\"] },\n"
                + "  { \"name\": \"system\", \"items\": [\"power\"] }\n"
                + "] }\n"
                + "```"
        },
        Key {
            key: "dock.items"
            value: []
            element: "string"
            among: "views"
            label: "Items (old form)"
            doc: "the old form of the dock, one flat list of view names in order: one section, no "
                + "dividers. Used only while `dock.sections` is empty; with both set, `dock.sections` wins "
                + "and the log warns that `dock.items` is ignored. An unknown name is left out."
            advanced: true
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
            key: "tray.hide"
            value: []
            element: "string"
            label: "Hidden items"
            doc: "tray items not shown, by id or title (any case; `myelin ipc call tray list` shows both)."
        },
        Key {
            key: "battery.low"
            value: 0.15
            min: 0
            max: 1
            label: "Low battery"
            doc: "below this charge (0 to 1) on battery, the bar's battery turns red."
        },
        Key {
            key: "vpn.enable"
            value: false
            label: "VPN"
            doc: "the VPN state, its dock icon and its row in the network view. Off by default: it shows "
                + "sample data until its module is built."
        },
        Key {
            key: "server.enable"
            value: false
            label: "Server"
            doc: "the Server state, its dock icon and its row in the network view. Off by default: it "
                + "shows sample data until its module is built."
        },
        Key {
            key: "notifications.popups"
            value: "queue"
            oneOf: ["queue", "replace"]
            label: "Peeks"
            doc: "`\"queue\"` (one peek at a time, the others wait) or `\"replace\"` (a new one replaces "
                + "the one showing; a non-critical one never replaces a critical one)."
        },
        Key {
            key: "notifications.queueMax"
            value: 32
            min: 1
            integer: true
            label: "Queue size"
            doc: "most peeks waiting (at least 1); when full, the oldest non-critical one stays in the "
                + "history only."
        },
        Key {
            key: "notifications.respectAppTimeout"
            value: true
            label: "App's own timeout"
            doc: "an app's own timeout wins over `timeout` (not for critical ones)."
        },
        Key {
            key: "notifications.timeout.low"
            value: 2500
            min: 0
            unit: "ms"
            label: "Low"
            doc: "ms the peek of a low-urgency notification shows (2.5 s); 0: until clicked or dismissed "
                + "(only with `stickyNormal: \"stay\"`)."
        },
        Key {
            key: "notifications.timeout.normal"
            value: 5000
            min: 0
            unit: "ms"
            label: "Normal"
            doc: "ms the peek of a normal notification shows (5 s); 0: until clicked or dismissed (only "
                + "with `stickyNormal: \"stay\"`)."
        },
        Key {
            key: "notifications.timeout.critical"
            value: 0
            min: 0
            unit: "ms"
            label: "Critical"
            doc: "ms the peek of a critical notification shows; 0 (the default): until clicked or dismissed."
        },
        Key {
            key: "notifications.stickyNormal"
            value: "cap"
            oneOf: ["cap", "stay"]
            label: "Without a timeout"
            doc: "a non-critical notification without a timeout (the app's 0, or `timeout` 0): `\"cap\"` "
                + "shows it for the normal timeout (5000 if that is 0), then it waits in the history; "
                + "`\"stay\"` keeps it on the peek."
        },
        Key {
            key: "notifications.repeekOnUpdate"
            value: "summary"
            oneOf: ["summary", "always", "never"]
            label: "Peek again on update"
            doc: "an app updates a notification that already peeked: peek it again when its summary "
                + "changed (`\"summary\"`), on any change (`\"always\"`) or `\"never\"`. A change of the "
                + "progress alone never peeks again."
        },
        Key {
            key: "notifications.dedupeWindow"
            value: 3000
            min: 0
            unit: "ms"
            label: "Repeats within"
            doc: "ms in which the same app, text and urgency again is dropped (the peek showing it gets "
                + "its time again); 0: off."
        },
        Key {
            key: "notifications.stackTags"
            value: true
            label: "Stack tags"
            doc: "the same stack tag from the same app replaces the earlier one."
        },
        Key {
            key: "notifications.progress"
            value: true
            label: "Progress bar"
            doc: "a progress bar from the `value` hint."
        },
        Key {
            key: "notifications.clickOpens"
            value: [{ app: "niri", summary: "Screenshot captured", open: "clipboard" }]
            each: r => {
                for (const k of Object.keys(r)) {
                    if (!["app", "summary", "open"].includes(k))
                        return `unknown key ${k}`;
                }
                for (const k of ["app", "summary"]) {
                    if (r[k] !== undefined && (typeof r[k] !== "string" || r[k] === ""))
                        return `${k} should be a non-empty string`;
                }
                if (r.app === undefined && r.summary === undefined)
                    return "needs app or summary";
                if (typeof r.open !== "string" || r.open === "")
                    return "needs open, a state name";
                return "";
            }
            label: "Click opens"
            doc: "what a click on the peek of a notification without actions opens, as rules `{ \"app\": "
                + "…, \"summary\": …, \"open\": … }`. `app` is the app name the notification carries "
                + "(niri's own: `\"niri\"`), `summary` its title; each is compared as the whole text, any "
                + "case, and one left out matches anything (a rule needs at least one of them). The first "
                + "rule that matches opens its `open` state (a name as for `island open`); without a match "
                + "the notifications view opens, and so it does with a name that isn't a state (a warning "
                + "in the log). A list you set replaces the default list, so copy the default rule to keep "
                + "it; an invalid rule (an unknown key, an empty or non-text `app`/`summary`, no `open`) "
                + "makes the whole list fall back to the default, with a warning. `[]`: no rules."
        },
        Key {
            key: "notifications.dnd.allowCritical"
            value: true
            label: "Critical during Do not disturb"
            doc: "critical ones still peek during Do not disturb."
        },
        Key {
            key: "notifications.dnd.morning"
            value: "08:00"
            pattern: /^([01][0-9]|2[0-3]):[0-5][0-9]$/
            hint: "HH:MM"
            label: "Morning"
            doc: "`HH:MM` where \"until morning\" ends (the next one)."
        },
        Key {
            key: "notifications.history.keep"
            value: "dismissed"
            oneOf: ["dismissed", "timeout"]
            label: "Keep"
            doc: "`\"dismissed\"` (an entry stays until dismissed or cleared) or `\"timeout\"` (it goes "
                + "when its peek times out, like mako; critical ones, ones without a timeout and ones that "
                + "never peeked stay)."
        },
        Key {
            key: "notifications.history.persist"
            value: true
            label: "Keep across restarts"
            doc: "keep the history across restarts (see Notifications)."
        },
        Key {
            id: historyMax

            key: "notifications.history.max"
            value: 100
            min: 1
            integer: true
            label: "Most entries"
            doc: "most entries in the history (at least 1); older entries go."
        },
        Renamed {
            key: "notifications.history.maxCount"
            to: historyMax
        },
        Key {
            key: "notifications.history.maxAgeDays"
            value: 7
            min: 0
            unit: "days"
            label: "Oldest entry"
            doc: "days an entry stays in the history (0: no limit); older entries go."
        },
        Key {
            key: "notifications.history.transient"
            value: false
            label: "Transient ones"
            doc: "keep transient notifications in the history too."
        },
        Key {
            key: "notifications.history.group"
            value: true
            label: "Group by app"
            doc: "group the history by app."
        },
        Key {
            key: "launcher.terminal"
            value: ["xdg-terminal-exec"]
            nonEmpty: true
            label: "Terminal"
            doc: "the command (a list, not empty) an app with `Terminal=true` and a command run with "
                + "Shift+Enter run in; the command is appended, e.g. `[\"alacritty\", \"-e\"]`."
        },
        Key {
            key: "launcher.scope"
            value: true
            label: "Own scope"
            doc: "start each launch in its own systemd scope (see Launcher); `false` starts apps as the "
                + "shell's children (a shell restart ends them)."
        },
        Key {
            key: "launcher.calculator"
            value: "prefix"
            oneOf: ["prefix", "auto", "off"]
            label: "Calculator"
            doc: "`\"prefix\"` (`=` typed first switches to the calculator), `\"auto\"` (also any typed "
                + "text that is a calculation, its result above the apps; qalc only in the calculator) or "
                + "`\"off\"` (`=` is plain text)."
        },
        Key {
            key: "launcher.qalc"
            value: true
            label: "qalc"
            doc: "use qalc, when it is on `PATH`, for what the built-in calculator can't read."
        },
        Key {
            key: "launcher.run"
            value: true
            label: "Command mode"
            doc: "the command mode (`$` typed first); off, `$` is plain text (and `launcher.shiftEnter: "
                + "\"run\"` runs nothing)."
        },
        Key {
            key: "launcher.tab"
            value: "mode"
            oneOf: ["mode", "next"]
            label: "Tab"
            doc: "`\"mode\"` (Tab switches between apps, calculator and command, Shift+Tab back) or "
                + "`\"next\"` (Tab and Shift+Tab move the selection like Down and Up)."
        },
        Key {
            key: "launcher.maxResults"
            value: 50
            min: 1
            integer: true
            label: "Most results"
            doc: "most apps listed (at least 1)."
        },
        Key {
            key: "launcher.rows"
            value: 8
            min: 1
            integer: true
            label: "Rows"
            doc: "rows the list shows before it scrolls (a whole number, at least 1); the panel's height "
                + "limit still applies."
        },
        Key {
            key: "launcher.frecency"
            value: 14
            min: 1
            unit: "days"
            label: "Launches count half after"
            doc: "days after which a launch counts half as much in the order of the apps (at least 1; see "
                + "Launcher)."
        },
        Key {
            key: "launcher.history"
            value: 20
            min: 0
            integer: true
            label: "Recent commands"
            doc: "commands kept for the command mode's Recent list (a whole number, at least 0); 0 keeps "
                + "none and empties the file, a lower number shortens it at once."
        },
        Key {
            key: "launcher.shiftEnter"
            value: "workspace"
            oneOf: ["workspace", "run"]
            label: "Shift+Enter"
            doc: "Shift+Enter in the app search: `\"workspace\"` (the selected app on a new empty "
                + "workspace) or `\"run\"` (the typed text as a command)."
        },
        Key {
            key: "launcher.escape"
            value: "clear"
            oneOf: ["clear", "close"]
            label: "Escape"
            doc: "`\"clear\"` (Esc empties the field, closes on an empty one) or `\"close\"` (Esc closes "
                + "at once). The clipboard's search field follows it too."
        },
        Key {
            key: "clipboard.watch"
            value: true
            label: "Watch"
            doc: "the shell stores what is copied (see Clipboard); `false` stores nothing new, the panel "
                + "still shows what is kept."
        },
        Key {
            key: "clipboard.history"
            value: "session"
            oneOf: ["session", "persistent"]
            label: "History"
            doc: "`\"session\"` (until logout, in RAM) or `\"persistent\"` (on disk, across reboots). "
                + "Pinned entries persist either way."
        },
        Key {
            key: "clipboard.max"
            value: 100
            min: 1
            integer: true
            label: "History size"
            doc: "most history entries (at least 1); the oldest go first. A longer history is cut to it at "
                + "the next copy, for good."
        },
        // Old key: 0 = not set
        Key {
            key: "clipboard.maxItems"
            value: 0
            min: 0
            integer: true
            replacedBy: "clipboard.max"
            doc: "an old key, still read: while it is set (not `0`), it wins over `clipboard.max`, with a "
                + "warning in the log."
        },
        Key {
            key: "clipboard.images"
            value: true
            label: "Images"
            doc: "store copied images (png, jpeg, gif, bmp, tiff; up to 5 MB, a bigger one is kept as a "
                + "row \"Image too large\")."
        },
        Key {
            key: "clipboard.maxImages"
            value: 50
            min: 0
            integer: true
            label: "Most images"
            doc: "most images in the history (0 or more); the oldest go first, also once the images add up "
                + "to more than 256 MiB."
        },
        Key {
            key: "clipboard.onPick"
            value: "paste"
            oneOf: ["paste", "copy"]
            label: "Enter"
            doc: "what Enter and a click do: `\"paste\"` (copy, then paste into the window below) or "
                + "`\"copy\"`; Shift+Enter does the other."
        },
        Key {
            key: "clipboard.pasteKeys"
            value: "shift-insert"
            oneOf: ["shift-insert", "auto", "ctrl-v", "ctrl-shift-v"]
            label: "Paste keys"
            doc: "the keys a paste sends: `\"shift-insert\"` (the entry also goes on the PRIMARY "
                + "selection, which many terminals paste on Shift+Insert; when that fails, the `\"auto\"` "
                + "keys), `\"auto\"` (Ctrl+Shift+V in `terminals`, else Ctrl+V; images always Ctrl+V), "
                + "`\"ctrl-v\"` or `\"ctrl-shift-v\"`. Only `\"shift-insert\"` sets PRIMARY."
        },
        Key {
            key: "clipboard.terminals"
            value: [
                "Alacritty", "kitty", "foot", "footclient", "org.wezfurlong.wezterm",
                "com.mitchellh.ghostty", "org.gnome.Console", "org.gnome.Ptyxis", "org.kde.konsole",
                "konsole", "xterm", "st", "st-256color", "com.raggesilver.BlackBox", "rio"
            ]
            label: "Terminals"
            doc: "app ids (as the compositor reports them, any case) that get Ctrl+Shift+V under "
                + "`pasteKeys` `\"auto\"` (and when Shift+Insert falls back to it). A list you set replaces "
                + "the default list, so copy the defaults you want to keep."
        },
        Key {
            key: "clipboard.pasteDelay"
            value: 100
            min: 0
            max: 2000
            integer: true
            unit: "ms"
            label: "Paste delay"
            doc: "ms between the window getting the keyboard back and the keys (0 to 2000)."
            advanced: true
        },
        Key {
            key: "clipboard.honorClear"
            value: true
            label: "Honour a clear"
            doc: "a program clearing the clipboard removes its copy from the history."
        },
        Key {
            key: "wallpaper.enable"
            value: true
            label: "Wallpaper"
            doc: "the shell draws the wallpaper; `false` for another wallpaper tool."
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
        },
        Key {
            id: displayStep

            key: "display.step"
            value: 5
            min: 1
            max: 50
            integer: true
            unit: "%"
            label: "Step"
            doc: "percent per key press (1 to 50)."
        },
        Key {
            id: displayDdc

            key: "display.ddc"
            value: true
            label: "External monitors"
            doc: "external monitors over DDC/CI (ddcutil)."
        },
        Key {
            key: "brightness.keys"
            value: "all"
            oneOf: ["all", "focused"]
            label: "Keys change"
            doc: "what the brightness keys change: `\"all\"` displays or the one on the `\"focused\"` "
                + "output (all when that output has none)."
        },
        Key {
            key: "brightness.curve"
            value: "exponential"
            oneOf: ["exponential", "linear"]
            label: "Curve"
            doc: "the laptop panel's levels: `\"exponential\"` (like `brightnessctl -e`) or `\"linear\"`; "
                + "external monitors and the keyboard light are always linear."
        },
        Key {
            key: "brightness.exponent"
            value: 4
            min: 1
            max: 10
            label: "Exponent"
            doc: "the exponential curve's exponent (1 to 10; brightnessctl's `-e` is 4)."
        },
        Key {
            key: "brightness.min"
            value: 1
            min: 0
            integer: true
            label: "Lowest level"
            doc: "the lowest raw value the panel is set to (a whole number, 0 or more; 0 allows off)."
        },
        Renamed {
            key: "brightness.step"
            to: displayStep
        },
        Renamed {
            key: "brightness.ddc"
            to: displayDdc
        },
        // 1 to 199 count as 200 (Brightness.qml)
        Key {
            key: "brightness.poll"
            value: 1000
            min: 0
            max: 60000
            integer: true
            unit: "ms"
            label: "Read every"
            doc: "ms between reads of the panel's and the keyboard light's files, for changes their watch "
                + "misses (0 to 60000; 0: off; below 200 counts as 200)."
            advanced: true
        },
        Key {
            key: "lock.background"
            value: "color"
            oneOf: ["color", "wallpaper"]
            label: "Background"
            doc: "`\"color\"` (the theme's ground colour) or `\"wallpaper\"` (the wallpaper of each "
                + "monitor, dimmed; it loads after the first frame)."
        },
        Key {
            key: "lock.clock"
            value: true
            label: "Clock"
            doc: "the clock and date above the ring."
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
            doc: "a playing media player holds the idle stages off."
        }
    ]
}
