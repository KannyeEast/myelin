pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

import qs.registry

// Runtime settings from settings files, reloaded on change.
//
// Layers, later ones win: the defaults below < the system files
// (myelin/settings.json in each $XDG_CONFIG_DIRS folder, else
// /etc/xdg/myelin/settings.json; the NixOS module writes that one) < the
// user's file ($XDG_CONFIG_HOME/myelin/settings.json, else
// ~/.config/myelin/settings.json; hand-written or by home-manager) <
// overrides from the settings page (in ~/.local/state/myelin/, not built yet).
// All of them use the same keys. Every file is optional and may set only some
// keys; every key has a default here. Objects merge key by key, anything else
// replaces. A value of the wrong type, an invalid colour, a value outside its
// allowed ones (`rules`) or an unknown key is reported with a warning naming
// its file, and the value of the layers below is used instead.
Singleton {
    id: root

    // Only keys that something uses go in; a feature adds its keys when it lands.
    readonly property var defaults: ({
            outputs: {
                // Output name (e.g. "DP-1") or a part of the model name of the
                // monitor that carries the island. Empty: the largest monitor.
                main: ""
            },
            // The colours of theme.source "palette"
            palette: {
                background: "#0c0c12",
                surface: "#1c1e27",
                selection: "#323947",
                muted: "#3f4757",
                text: "#a5b6cf",
                textBright: "#e6e8ee",
                accent: "#8aa2ff",
                urgent: "#ff6b7a",
                green: "#95d3af",
                yellow: "#f1d8a5",
                magenta: "#c79bf0",
                cyan: "#98d3ee"
            },
            fonts: {
                // The island's text; mono only for code, commands and keys
                // (both come with the package)
                ui: "Adwaita Sans",
                uiSize: 11,
                mono: "Adwaita Mono",
                monoSize: 11,
                // The island's font size in px before island.scale, also
                // its unit: every size that holds text (bar and row
                // heights, dock items, panel widths, peeks) follows it
                size: 12
            },
            theme: {
                // Where the colour set comes from: "gnome" (libadwaita's
                // colours with GNOME's style and accent, followed live;
                // Adwaita's shadow) or "palette" (the palette keys; the
                // classic shadow)
                source: "gnome",
                // "auto" (GNOME's color-scheme), "dark" or "light": GNOME's
                // light or dark style; no effect with "palette"
                mode: "auto",
                // Section labels: "heading" (sentence case, bold) or "caps"
                // (small, upper case, letter-spaced)
                labels: "heading"
            },
            bluetooth: {
                // The shell is BlueZ's pairing agent (PIN, passkey, confirm,
                // incoming pairing). Off for a system that runs its own agent.
                agent: true
            },
            island: {
                // The states that can open (keybind, IPC, dock, a peek click);
                // one left out has no dock icon. Rest, the bar and peeks
                // always exist; VPN and Server have their own vpn.enable and
                // server.enable. Default and names: the views
                // shell/registry/Views.qml turns on with this setting.
                states: Views.coreIds,
                hover: {
                    // The pointer at the top edge opens the bar; false: only
                    // keybinds, IPC and peeks open the island
                    open: true,
                    // ms the pointer rests on the notch before the bar opens,
                    // and after it left the hover-opened bar (bar, dock and
                    // an open panel count as one area) before it closes
                    openDelay: 120,
                    closeDelay: 350
                },
                // A state opened on purpose (keybind, dock click) closes this
                // many ms after the pointer left it, unless a text field is
                // open; 0: it never closes on leave (Escape, a click outside
                // or its action done close it)
                closeDelay: 3000,
                // A keybind pressed on another monitor moves the keyboard focus
                // to the island's; when the island closes, the focus goes back
                // to that monitor (its window). false: it stays on the
                // island's monitor.
                restoreFocus: true,
                // Old keys, still read while set (a set one wins over
                // peek.hold.level, with a warning): ms a volume, brightness or
                // keyboard light peek stays; -1 = not set
                peek: {
                    volume: -1,
                    brightness: -1,
                    keyboard: -1
                },
                // The line between the bar and the dock: "hairline" (one
                // faded line), "groove" (a dark line over a light one),
                // "auto" (the groove on a dark surface, the hairline on a
                // light one)
                separator: "hairline",
                // The drop shadow under the island
                shadow: true,
                // How opaque the bar, the dock and peeks are (0.8..1);
                // panels 0.01 less
                opacity: 0.97,
                // Multiplies every corner radius of the island (0..1.5);
                // 0 is square
                radius: 1,
                // Multiplies every size of the island (0.8..1.5), on top of
                // the output's scale: heights, widths, gaps, icons, the
                // font size. 1 is the design's size; the default gives
                // Adwaita's 39 px rows and 14 px text. Not the lock screen,
                // the side monitors' notch or the rest notch.
                scale: 1.15,
                // How the island moves: "full"; "reduced": the shape jumps,
                // content still fades, nothing rises or slides, no synth;
                // "off": nothing animates, states switch in one frame
                motion: "full",
                // Divides every duration (0.5..2): 2 is twice as fast, 0.5
                // half as fast
                speed: 1,
                fullscreen: {
                    // A fullscreen window on the island's output (a video)
                    // hides the rest notch and the hover zone; on a side
                    // monitor it hides that monitor's notch
                    hide: true,
                    // Old key, still read while set (it wins over
                    // peek.fullscreen, with a warning): "show" reads as
                    // peek.fullscreen "all", "wait" as "quiet"; "" = not set
                    notifications: ""
                }
            },
            // Peeks: the compact view of one event over the rest notch. One
            // shows at a time; a notification's time comes from
            // notifications.timeout.
            peek: {
                hold: {
                    // ms a volume, brightness or keyboard light peek stays
                    // after the last key; 0 = until clicked or dismissed
                    level: 1200,
                    // ms a status peek (output or keyboard layout switched)
                    // stays; 0 = until clicked or dismissed
                    status: 1500
                },
                // Volume, brightness and keyboard light keys peek
                level: true,
                // The default output switching to another device and the
                // keyboard layout switching peek
                status: true,
                // Notifications peek; false: they only go to the history
                // (critical ones still peek)
                notifications: true,
                // While a fullscreen window covers the island's monitor:
                // "quiet" (level keys and critical notifications only),
                // "all" (also the others and status peeks; low ones still
                // wait) or "none". A pairing request always peeks.
                fullscreen: "quiet",
                // s: a notification that waited out a fullscreen window
                // peeks once the window is gone only if it came within
                // this long; older ones stay in the history. 0 = none peeks
                // afterwards.
                fullscreenWait: 300,
                // A notification that comes while the bar or a panel is
                // open: "history" (it goes to the history, the bell's
                // badge pulses; critical ones still peek after) or "after"
                // (it peeks once the island is back at rest)
                whileOpen: "history",
                // More non-critical notifications waiting than this collapse
                // into one summary peek ("4 new · Signal, Thunderbird");
                // 0: never
                collapse: 3,
                // A click on a notification peek: "action" runs its
                // default action (else its first; without actions it opens
                // what notifications.clickOpens names); "panel" always
                // opens that state (the notifications view by default)
                click: "action"
            },
            bar: {
                // What the bar shows in each zone, in order: "workspaces"
                // (the dots), "clock", "layout" (the keyboard layout's short
                // name, see `layout` below), "tray", "battery" (see `battery`
                // below). The centre zone sits in the middle of the bar; a
                // name may appear more than once. A 1 x 14 divider parts the battery
                // from its neighbours in the zone.
                left: ["workspaces"],
                center: ["clock"],
                right: ["layout", "tray", "battery"],
                // Dots rising from the bottom edge in the free space while
                // audio plays (cava's spectrum; full motion only); off:
                // cava doesn't run
                synth: true,
                // The caption slot: hovering a dock icon, a workspace dot,
                // the clock, the keyboard layout, the battery, a tray item or
                // `+n` names it (and its one fact) in the centre zone, in
                // place of the clock; false keeps the clock
                caption: true,
                // The battery: "auto" only with a laptop battery; "always"
                // also another power source UPower reports (a UPS on a
                // desktop), hidden only when there is none; "off" never
                battery: "auto",
                // The keyboard layout's short name ("EN"): "auto" only with
                // more than one layout; "off" never. A click switches to the
                // next layout, the wheel to the next or previous one.
                layout: "auto",
                tray: {
                    // "accent" draws the tray icons in the accent colour, "mono" in
                    // the dim text colour, both with
                    // their own colours under the pointer and while an item
                    // asks for attention; "color" always in their own
                    tint: "accent",
                    // Most tray icons on the bar; the others go behind a +n
                    // chip that opens the tray list. 0: no count limit (the
                    // icons fold only when the bar would pass its width
                    // limit, 60 % of the output)
                    max: 6
                }
            },
            workspaces: {
                // Dots also for workspaces without a window; false shows
                // only the ones with windows and the active one
                empty: true
            },
            clock: {
                // Qt date formats (HH:mm, h:mm AP, ddd d MMM, …); text in
                // single quotes stays as it is. The clock ticks every second
                // while a format shows seconds (s).
                time: "HH:mm",
                date: "ddd d MMM",
                // The bar's clock: {time} and {date} stand for the two above
                bar: "{time} · {date}"
            },
            dock: {
                // The icons under the bar: sections in order, each a name
                // (a label only, never shown) and its view ids in order; a
                // divider between sections. A state that is off
                // (island.states, vpn.enable, server.enable) has no icon, and
                // a section left without icons drops with its divider.
                // Empty: the registry's groups (shell/registry/Views.qml:
                // find, connect, listen, look, system).
                sections: [],
                // The old form: one flat list of view ids, one section. Used
                // only while `sections` is empty.
                items: [],
                // The bell's count of unseen notifications (99+ at most)
                badges: true,
                // The media icon: "always", or "auto": only while a player
                // exists (or the media panel is open)
                media: "always"
            },
            tray: {
                // Tray items not shown, by id or title (any case);
                // `myelin ipc call tray list` lists both
                hide: []
            },
            battery: {
                // Below this charge (0..1) on battery, the bar's battery is red
                low: 0.15
            },
            vpn: {
                // The VPN state, its dock icon and its row in the network
                // view (sample data until the VPN module is built)
                enable: false
            },
            server: {
                // The Server state, its dock icon and its row in the network
                // view (sample data until the Server module is built)
                enable: false
            },
            notifications: {
                // "queue": one peek at a time, the others wait their turn.
                // "replace": a new one replaces the one showing.
                popups: "queue",
                // Most peeks waiting; when full, the oldest non-critical one
                // stays in the history only
                queueMax: 32,
                // An app's own timeout wins over the ones below (0 from the
                // app: no timeout); not for critical ones
                respectAppTimeout: true,
                // ms a peek shows, by urgency; 0 = until clicked or dismissed
                timeout: {
                    low: 2500,
                    normal: 5000,
                    critical: 0
                },
                // A non-critical one without a timeout: "cap" shows it for the
                // normal timeout, then it waits in the history; "stay" keeps it
                stickyNormal: "cap",
                // An app updates a notification that already peeked: peek it
                // again when its "summary" changed, "always" or "never".
                // A progress change alone never peeks again.
                repeekOnUpdate: "summary",
                // ms within which the same app, text and urgency counts as a
                // repeat and is dropped; 0 = off
                dedupeWindow: 3000,
                // A notification with the same stack tag (x-canonical-private-
                // synchronous, x-dunst-stack-tag) from the same app replaces
                // the earlier one
                stackTags: true,
                // A progress bar from the "value" hint
                progress: true,
                // A click on the peek of a notification without actions
                // opens the state of the first rule that matches (app name
                // and summary: whole text, any case; one left out matches
                // any), else the notifications view. niri's screenshot
                // notification: the image is in the clipboard.
                clickOpens: [
                    {
                        app: "niri",
                        summary: "Screenshot captured",
                        open: "clipboard"
                    }
                ],
                dnd: {
                    // Critical ones still peek during Do not disturb
                    allowCritical: true,
                    // "Until morning" ends at the next of this time (HH:MM)
                    morning: "08:00"
                },
                history: {
                    // "dismissed": an entry stays until dismissed or cleared.
                    // "timeout": it goes when its peek times out (critical
                    // ones and ones that never peeked stay).
                    keep: "dismissed",
                    // Kept across restarts in $XDG_STATE_HOME/myelin/
                    persist: true,
                    maxCount: 100,
                    // 0 = no age limit
                    maxAgeDays: 7,
                    // Also keep notifications the app marked as transient
                    transient: false,
                    // One group per app
                    group: true
                }
            },
            launcher: {
                // Runs an app whose desktop entry asks for a terminal
                // (Terminal=true): this command, then the app's command
                terminal: ["xdg-terminal-exec"],
                // Each launch gets its own systemd scope under app.slice
                // (systemd-run), so it lives on when the shell restarts
                scope: true,
                // "prefix": "=" typed first switches to the calculator;
                // "auto": also anything typed that is a calculation; "off"
                calculator: "prefix",
                // In the calculator mode, qalc (when on PATH) answers what the
                // built-in can't: units, functions, conversions
                qalc: true,
                // "$" typed first switches to the command mode
                run: true,
                // "mode": Tab switches between apps, calculator and command
                // (Shift+Tab backwards); "next": Tab and Shift+Tab move the
                // selection like Down and Up
                tab: "mode",
                // Most results listed
                maxResults: 50,
                // Rows the list shows before it scrolls (never taller than
                // the panel can be)
                rows: 8,
                // Days after which a launch counts half as much in the
                // order of the apps (at least 1)
                frecency: 14,
                // Commands kept for the command mode's Recent list (0: none,
                // and the file is emptied)
                history: 20,
                // Shift+Enter in the app search: "workspace" opens the
                // selected app on a new empty workspace; "run" runs the typed
                // text as a command
                shiftEnter: "workspace",
                // Esc in the launcher and the clipboard: "clear" empties the
                // field, and closes on an empty one; "close" closes at once
                escape: "clear"
            },
            clipboard: {
                // The shell keeps the history itself (cliphist + wl-paste);
                // off: no new entries, the panel still shows what is kept
                watch: true,
                // "session": in $XDG_RUNTIME_DIR, gone at logout or reboot;
                // "persistent": in $XDG_STATE_HOME/myelin/. Pinned entries
                // always persist.
                history: "session",
                // History entries kept; the oldest go first. A history
                // longer than this is cut at the next copy, for good.
                max: 100,
                // Old key, still read while set (it wins over max, with a
                // warning): history entries kept; 0 = not set
                maxItems: 0,
                // Images are kept (with thumbnails in the panel); at most
                // maxImages of them and 256 MiB together, the oldest go
                // first. 0 keeps none. One over 5 MB (cliphist's limit) is
                // kept as a row "Image too large".
                images: true,
                maxImages: 50,
                // Enter on an entry: "paste" copies it and pastes it into the
                // focused window, "copy" only copies; Shift+Enter does the other
                onPick: "paste",
                // Keys the paste sends: "shift-insert" (the entry also goes
                // on the PRIMARY selection, which many terminals paste on
                // Shift+Insert; when that fails, the "auto" keys), "ctrl-v",
                // "ctrl-shift-v", or "auto":
                // Ctrl+Shift+V in the terminals below and Ctrl+V elsewhere
                // (images always Ctrl+V)
                pasteKeys: "shift-insert",
                // App ids (as the compositor reports them, any case) that
                // get Ctrl+Shift+V under pasteKeys "auto" (and its fallback)
                terminals: ["Alacritty", "kitty", "foot", "footclient", "org.wezfurlong.wezterm", "com.mitchellh.ghostty", "org.gnome.Console", "org.gnome.Ptyxis", "org.kde.konsole", "konsole", "xterm", "st", "st-256color", "com.raggesilver.BlackBox", "rio"],
                // ms between the window getting the keyboard back and the keys
                pasteDelay: 100,
                // A program clearing the clipboard (empty text, e.g. a
                // password manager after N seconds) removes its copy from
                // the history
                honorClear: true
            },
            wallpaper: {
                // The shell draws the wallpaper (a background layer surface
                // per monitor); off for another wallpaper tool
                enable: true,
                // The picker's images ("~" is the home folder)
                dir: "~/Pictures/Wallpapers",
                // Shown while nothing has been picked yet; "" = only the colour
                default: "",
                // "fill" covers the monitor (cropping), "fit" shows all of it,
                // "stretch", "center" (native size), "tile"
                fit: "fill",
                // Behind the image, and alone while there is none
                color: "#000000",
                // ms of the crossfade to a new image; 0 = at once
                transition: 400,
                // The desktop shows the image selected in the picker before
                // Enter; closing the picker without Enter goes back
                preview: false,
                // "off"; "timed": a random other image every `interval`
                // minutes; "login": one at the first start of a session
                rotate: "off",
                interval: 30,
                // Each monitor its own image: the picker and IPC set change
                // the island's monitor only, the others keep theirs (a
                // monitor without one shows the shared one)
                perOutput: false
            },
            brightness: {
                // The brightness keys (IPC brightness up/down/set) change
                // "all" displays, or only the one on the "focused" output
                // (all when that one has none)
                keys: "all",
                // The built-in panel's levels: "exponential" like
                // brightnessctl -e (finer steps when dark), or "linear".
                // External monitors and the keyboard light are linear.
                curve: "exponential",
                exponent: 4,
                // Lowest raw value the built-in panel is set to (like
                // brightnessctl -n), so it never goes black; 0 allows off
                min: 1,
                // Percent per key press
                step: 5,
                // External monitors over DDC/CI (ddcutil)
                ddc: true,
                // ms between reads of the built-in panel and the keyboard
                // light, for changes their file watch misses; 0 = off
                poll: 1000
            },
            lock: {
                // Behind the lock screen: "color" (the theme's ground) or
                // "wallpaper" (the current wallpaper, dimmed)
                background: "color",
                // Clock and date above the password ring
                clock: true,
                // Lock before the system sleeps (holds logind's sleep delay
                // until the lock is up)
                beforeSleep: true,
                // logind's Unlock (loginctl unlock-session(s), only the same
                // user or root can send it) unlocks
                logindUnlock: true,
                // The PAM service that checks the password: the file `service`
                // in `directory`; "" is /etc/pam.d (the NixOS module makes
                // /etc/pam.d/myelin), and without that file the package's own
                // (pam_unix). A missing file falls back the same way.
                pam: {
                    directory: "",
                    service: "myelin"
                }
            },
            idle: {
                // Seconds without input until each stage; 0 = off. Apps that
                // inhibit idle (a playing video) hold them all off.
                lock: 900,
                monitorsOff: 1200,
                // Seconds before the lock stage the screens dim (fading to
                // dimOpacity black); input brings them back
                dim: 0,
                dimOpacity: 0.6,
                suspend: 0,
                // A playing media player (MPRIS) holds the stages off too,
                // also for players that don't inhibit idle themselves
                inhibitWhenPlaying: false
            }
        })

    // Allowed values and ranges, by key path. A value outside them gets a
    // warning and the default, like a value of the wrong type.
    // oneOf: the allowed strings; min: the smallest number; max: the largest
    // number; integer: whole numbers only; pattern + hint: a string format;
    // color: a colour Qt can read (the palette's keys are checked so without a
    // rule); element: the kind of an array's items (else the kind of the
    // default's first item); nonEmpty: an array needs at least one item; each:
    // function(item) giving what is wrong with one array item, or "" (one bad
    // item drops the whole array); whole: function(array) giving what is
    // wrong across its items, or "" (runs once every item passed `each`).
    readonly property var rules: ({
            "island.states": {
                each: among(Views.coreIds)
            },
            "island.hover.openDelay": {
                min: 0,
                integer: true
            },
            "island.hover.closeDelay": {
                min: 0,
                integer: true
            },
            "island.closeDelay": {
                min: 0
            },
            "island.peek.volume": {
                min: -1
            },
            "island.peek.brightness": {
                min: -1
            },
            "island.peek.keyboard": {
                min: -1
            },
            "island.separator": {
                oneOf: ["hairline", "groove", "auto"]
            },
            "island.opacity": {
                min: 0.8,
                max: 1
            },
            "island.radius": {
                min: 0,
                max: 1.5
            },
            "island.scale": {
                min: 0.8,
                max: 1.5
            },
            "island.motion": {
                oneOf: ["full", "reduced", "off"]
            },
            "island.speed": {
                min: 0.5,
                max: 2
            },
            "island.fullscreen.notifications": {
                oneOf: ["", "wait", "show"]
            },
            "peek.hold.level": {
                min: 0
            },
            "peek.hold.status": {
                min: 0
            },
            "peek.fullscreen": {
                oneOf: ["quiet", "all", "none"]
            },
            "peek.fullscreenWait": {
                min: 0
            },
            "peek.whileOpen": {
                oneOf: ["history", "after"]
            },
            "peek.click": {
                oneOf: ["action", "panel"]
            },
            "peek.collapse": {
                min: 0,
                integer: true
            },
            "bar.left": {
                each: among(barParts)
            },
            "bar.center": {
                each: among(barParts)
            },
            "bar.right": {
                each: among(barParts)
            },
            "bar.battery": {
                oneOf: ["auto", "always", "off"]
            },
            "bar.layout": {
                oneOf: ["auto", "off"]
            },
            "bar.tray.tint": {
                oneOf: ["accent", "mono", "color"]
            },
            "bar.tray.max": {
                min: 0,
                integer: true
            },
            "clock.time": {
                pattern: /./,
                hint: "a Qt time format (e.g. HH:mm)"
            },
            "clock.date": {
                pattern: /./,
                hint: "a Qt date format (e.g. ddd d MMM)"
            },
            "fonts.size": {
                min: 8,
                max: 24,
                integer: true
            },
            "theme.source": {
                oneOf: ["gnome", "palette"]
            },
            "theme.mode": {
                oneOf: ["auto", "dark", "light"]
            },
            "theme.labels": {
                oneOf: ["heading", "caps"]
            },
            "dock.sections": {
                element: "object",
                each: s => {
                    for (const k of Object.keys(s)) {
                        if (!["name", "items"].includes(k))
                            return `unknown key ${k}`;
                    }
                    if (typeof s.name !== "string")
                        return "needs name, a string";
                    if (!Array.isArray(s.items))
                        return "needs items, a list of view names";
                    for (const id of s.items) {
                        if (!Views.ids.includes(id))
                            return `unknown name "${id}" (known: ${Views.ids.join(", ")})`;
                    }
                    return "";
                },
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
            },
            "dock.items": {
                element: "string",
                each: among(Views.ids)
            },
            "dock.media": {
                oneOf: ["always", "auto"]
            },
            "tray.hide": {
                element: "string"
            },
            "battery.low": {
                min: 0,
                max: 1
            },
            "notifications.popups": {
                oneOf: ["queue", "replace"]
            },
            "notifications.queueMax": {
                min: 1,
                integer: true
            },
            "notifications.timeout.low": {
                min: 0
            },
            "notifications.timeout.normal": {
                min: 0
            },
            "notifications.timeout.critical": {
                min: 0
            },
            "notifications.stickyNormal": {
                oneOf: ["cap", "stay"]
            },
            "notifications.repeekOnUpdate": {
                oneOf: ["summary", "always", "never"]
            },
            "notifications.dedupeWindow": {
                min: 0
            },
            "notifications.clickOpens": {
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
            },
            "notifications.dnd.morning": {
                pattern: /^([01][0-9]|2[0-3]):[0-5][0-9]$/,
                hint: "HH:MM"
            },
            "notifications.history.keep": {
                oneOf: ["dismissed", "timeout"]
            },
            "notifications.history.maxCount": {
                min: 1,
                integer: true
            },
            "notifications.history.maxAgeDays": {
                min: 0
            },
            "launcher.terminal": {
                nonEmpty: true
            },
            "launcher.calculator": {
                oneOf: ["prefix", "auto", "off"]
            },
            "launcher.tab": {
                oneOf: ["mode", "next"]
            },
            "launcher.maxResults": {
                min: 1,
                integer: true
            },
            "launcher.rows": {
                min: 1,
                integer: true
            },
            "launcher.frecency": {
                min: 1
            },
            "launcher.history": {
                min: 0,
                integer: true
            },
            "launcher.shiftEnter": {
                oneOf: ["workspace", "run"]
            },
            "launcher.escape": {
                oneOf: ["clear", "close"]
            },
            "clipboard.history": {
                oneOf: ["session", "persistent"]
            },
            "clipboard.max": {
                min: 1,
                integer: true
            },
            "clipboard.maxItems": {
                min: 0,
                integer: true
            },
            "clipboard.maxImages": {
                min: 0,
                integer: true
            },
            "clipboard.onPick": {
                oneOf: ["paste", "copy"]
            },
            "clipboard.pasteKeys": {
                oneOf: ["shift-insert", "auto", "ctrl-v", "ctrl-shift-v"]
            },
            "clipboard.pasteDelay": {
                min: 0,
                max: 2000,
                integer: true
            },
            "wallpaper.dir": {
                pattern: /^(~$|~\/|\/)/,
                hint: "an absolute path or ~/…"
            },
            "wallpaper.fit": {
                oneOf: ["fill", "fit", "stretch", "center", "tile"]
            },
            "wallpaper.color": {
                color: true
            },
            "wallpaper.transition": {
                min: 0,
                max: 5000,
                integer: true
            },
            "wallpaper.rotate": {
                oneOf: ["off", "timed", "login"]
            },
            "wallpaper.interval": {
                // Minutes; a Timer's interval is an int of ms (max ~35791 min)
                min: 1,
                max: 10080
            },
            "brightness.keys": {
                oneOf: ["all", "focused"]
            },
            "brightness.curve": {
                oneOf: ["exponential", "linear"]
            },
            "brightness.exponent": {
                min: 1,
                max: 10
            },
            "brightness.min": {
                min: 0,
                integer: true
            },
            "brightness.step": {
                min: 1,
                max: 50,
                integer: true
            },
            "brightness.poll": {
                // 1 to 199 count as 200 (Brightness.qml)
                min: 0,
                max: 60000,
                integer: true
            },
            "lock.background": {
                oneOf: ["color", "wallpaper"]
            },
            "lock.pam.directory": {
                pattern: /^(\/.*)?$/,
                hint: "an absolute path or \"\""
            },
            "lock.pam.service": {
                pattern: /^[^\/]+$/,
                hint: "a file name"
            },
            // Seconds; IdleMonitor turns them into ms in an int (below 2^31)
            "idle.lock": {
                min: 0,
                max: 2000000,
                integer: true
            },
            "idle.monitorsOff": {
                min: 0,
                max: 2000000,
                integer: true
            },
            "idle.dim": {
                min: 0,
                max: 2000000,
                integer: true
            },
            "idle.dimOpacity": {
                min: 0,
                max: 1
            },
            "idle.suspend": {
                min: 0,
                max: 2000000,
                integer: true
            }
        })

    // What the bar's zones can hold (bar.left, bar.center, bar.right)
    readonly property list<string> barParts: ["workspaces", "clock", "layout", "tray", "battery"]

    // An `each` rule for a list of names from a fixed set
    function among(names: var): var {
        return x => names.includes(x) ? "" : `unknown name "${x}" (known: ${names.join(", ")})`;
    }

    // Keys of earlier versions that are still read while set (not at their
    // default), and the key that replaces each; apply() warns about one that
    // is set
    readonly property var oldKeys: [
        {
            key: "island.peek.volume",
            use: "peek.hold.level"
        },
        {
            key: "island.peek.brightness",
            use: "peek.hold.level"
        },
        {
            key: "island.peek.keyboard",
            use: "peek.hold.level"
        },
        {
            key: "island.fullscreen.notifications",
            use: "peek.fullscreen"
        },
        {
            key: "clipboard.maxItems",
            use: "clipboard.max"
        }
    ]

    // What the user's file set, as parsed (for the settings page later)
    property var file: ({})
    // What each system file set, as parsed, by path ({} while it is missing)
    property var systemFiles: ({})
    // The defaults with each layer's valid values merged over them
    property var values: merge(defaults, {}, "", [])
    // Set once every file had its first read; until then a read only stores
    // its layer, so the start merges and warns once
    property bool started: false

    readonly property string mainOutput: values.outputs.main
    readonly property var palette: values.palette
    readonly property var fonts: values.fonts
    readonly property var theme: values.theme
    readonly property bool bluetoothAgent: values.bluetooth.agent
    readonly property var islandStates: values.island.states
    readonly property var hover: values.island.hover
    readonly property int islandCloseDelay: values.island.closeDelay
    readonly property bool islandRestoreFocus: values.island.restoreFocus
    readonly property var peek: values.peek
    // ms each level peek stays: peek.hold.level, or an old island.peek.<kind>
    // that is still set
    readonly property var peekDurations: {
        const hold = values.peek.hold.level;
        const out = {};
        for (const kind of ["volume", "brightness", "keyboard"]) {
            const key = "island.peek." + kind;
            out[kind] = valueAt(key) !== defaultAt(key) ? valueAt(key) : hold;
        }
        return out;
    }
    readonly property string islandSeparator: values.island.separator
    readonly property bool islandShadow: values.island.shadow
    readonly property real islandOpacity: values.island.opacity
    readonly property real islandRadius: values.island.radius
    readonly property real islandScale: values.island.scale
    readonly property string islandMotion: values.island.motion
    readonly property real islandSpeed: values.island.speed
    readonly property bool fullscreenHide: values.island.fullscreen.hide
    // peek.fullscreen, or what an old island.fullscreen.notifications that is
    // still set reads as
    readonly property string peekFullscreen: {
        const old = values.island.fullscreen.notifications;
        return old === "show" ? "all" : old === "wait" ? defaults.peek.fullscreen : values.peek.fullscreen;
    }
    readonly property var bar: values.bar
    readonly property var workspaces: values.workspaces
    readonly property var clock: values.clock
    readonly property var dock: values.dock
    // The dock's sections as the dock shows them: dock.sections, else
    // dock.items as one section, else the registry's groups
    readonly property var dockSections: dock.sections.length > 0 ? dock.sections : dock.items.length > 0 ? [
            {
                name: "items",
                items: dock.items
            }
        ] : Views.sections
    readonly property var tray: values.tray
    readonly property var battery: values.battery
    readonly property var vpn: values.vpn
    readonly property var server: values.server
    readonly property var notifications: values.notifications
    readonly property var launcher: values.launcher
    readonly property var clipboard: values.clipboard
    // History entries kept: clipboard.max, or an old clipboard.maxItems that
    // is still set
    readonly property int clipboardMax: valueAt("clipboard.maxItems") !== defaultAt("clipboard.maxItems") ? valueAt("clipboard.maxItems") : values.clipboard.max
    readonly property var wallpaper: values.wallpaper
    readonly property var brightness: values.brightness
    readonly property var lock: values.lock
    readonly property var idle: values.idle

    // The user's file
    readonly property string path: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/myelin/settings.json"

    // The system files, lowest priority first. XDG_CONFIG_DIRS lists the most
    // important folder first, so it is read backwards; unset or empty, it is
    // /etc/xdg. Relative folders are skipped (as the XDG spec says), a folder
    // listed twice counts once at its more important place, and the user's
    // own file is never a system file too.
    readonly property list<string> systemPaths: {
        const dirs = (Quickshell.env("XDG_CONFIG_DIRS") || "/etc/xdg").split(":");
        const out = [];
        for (const dir of dirs) {
            const p = dir.replace(/\/+$/, "") + "/myelin/settings.json";
            if (dir.startsWith("/") && p !== path && !out.includes(p))
                out.push(p);
        }
        return out.reverse();
    }

    function kind(v: var): string {
        return v === null ? "null" : Array.isArray(v) ? "array" : typeof v;
    }

    // Merges `over` into a fresh copy of `def`, key by key: objects merge,
    // anything else replaces. `def` has every key of `defaults` (the defaults
    // or an earlier layer's merge), so a bad value in `over` falls back to
    // `def`'s. `prefix` is the key path. Each problem goes into `found` as
    // { key, text } or { key, unknown: true }. Arrays are copied, so no one
    // can change the defaults through `values`.
    function merge(def: var, over: var, prefix: string, found: var): var {
        for (const k of Object.keys(over)) {
            if (!(k in def))
                found.push({
                    key: prefix + k,
                    unknown: true
                });
        }
        const out = {};
        for (const k of Object.keys(def)) {
            const key = prefix + k;
            const d = def[k];
            const v = over[k];
            const fallback = kind(d) === "object" ? merge(d, {}, key + ".", found) : kind(d) === "array" ? d.slice() : d;
            if (v === undefined) {
                out[k] = fallback;
            } else if (kind(v) !== kind(d)) {
                found.push({
                    key: key,
                    text: `should be ${kind(d)}, not ${kind(v)}`
                });
                out[k] = fallback;
            } else if (kind(d) === "object") {
                out[k] = merge(d, v, key + ".", found);
            } else if (prefix === "palette." && !isColor(v)) {
                found.push({
                    key: key,
                    text: `is not a colour: ${v}`
                });
                out[k] = d;
            } else {
                const problem = check(key, v);
                if (problem !== "")
                    found.push({
                        key: key,
                        text: problem
                    });
                out[k] = problem !== "" ? fallback : kind(v) === "array" ? v.slice() : v;
            }
        }
        return out;
    }

    // What is wrong in a settings object, one text per problem, or [] when
    // nothing is. The Nix build's settings check (nix/settings-check.nix)
    // runs this over the file it writes.
    function problems(obj: var): var {
        if (kind(obj) !== "object")
            return [`should hold an object, not ${kind(obj)}`];
        const found = [];
        merge(defaults, obj, "", found);
        return found.map(p => p.unknown ? `unknown key ${p.key}` : `${p.key} ${p.text}`);
    }

    // The value of `defaults` at a key path like "bar.left"
    function defaultAt(key: string): var {
        return key.split(".").reduce((o, k) => o === undefined ? undefined : o[k], defaults);
    }

    // The value of `values` at a key path like "vpn.enable"
    function valueAt(key: string): var {
        return key.split(".").reduce((o, k) => o === undefined ? undefined : o[k], values);
    }

    // What is wrong with a value of the right kind under `rules`, or "". An
    // array's items must be of the kind of the default's items (an earlier
    // layer's empty array doesn't turn that off)
    function check(key: string, v: var): string {
        const rule = rules[key] ?? {};
        if (kind(v) === "array") {
            const d = defaultAt(key) ?? [];
            const want = rule.element ?? (d.length > 0 ? kind(d[0]) : "");
            const bad = want === "" ? -1 : v.findIndex(x => kind(x) !== want);
            if (bad >= 0)
                return `should hold only ${want} values, not ${kind(v[bad])}`;
            for (let i = 0; rule.each && i < v.length; i++) {
                const problem = rule.each(v[i]);
                if (problem !== "")
                    return `item ${i + 1}: ${problem}`;
            }
            const across = rule.whole ? rule.whole(v) : "";
            if (across !== "")
                return across;
            return rule.nonEmpty && v.length === 0 ? "should not be empty" : "";
        }
        if (rule.oneOf && !rule.oneOf.includes(v))
            return `should be one of ${rule.oneOf.map(x => `"${x}"`).join(", ")}, not "${v}"`;
        if (rule.min !== undefined && v < rule.min)
            return `should be at least ${rule.min}, not ${v}`;
        if (rule.max !== undefined && v > rule.max)
            return `should be at most ${rule.max}, not ${v}`;
        if (rule.integer && !Number.isInteger(v))
            return `should be a whole number, not ${v}`;
        if (rule.pattern && !rule.pattern.test(v))
            return `should look like ${rule.hint}, not "${v}"`;
        if (rule.color && !isColor(v))
            return `is not a colour: ${v}`;
        return "";
    }

    function isColor(v: string): bool {
        try {
            Qt.color(v);
            return true;
        } catch (e) {
            return false;
        }
    }

    // The text of a file as a settings object, or null (with a warning) when
    // it isn't one
    function parse(text: string, name: string): var {
        let parsed;
        try {
            parsed = JSON.parse(text);
        } catch (e) {
            // Also an empty file, which an editor may leave for a moment while saving
            console.warn(`settings: ${name} is not valid JSON (${e.message}); keeping its last good settings`);
            return null;
        }
        if (kind(parsed) !== "object") {
            console.warn(`settings: ${name} should hold an object, not ${kind(parsed)}; keeping its last good settings`);
            return null;
        }
        return parsed;
    }

    // Takes `text` as the user's file and merges at once (the gallery loads
    // its scenarios' settings through this)
    function load(text: string): void {
        if (readUser(text))
            apply();
    }

    // Stores `text` as the user's layer; false when it isn't a settings object
    function readUser(text: string): bool {
        const parsed = parse(text, path);
        if (parsed === null)
            return false;
        file = parsed;
        return true;
    }

    // Stores `text` as the layer of the system file at `p`; null: the file is
    // missing
    function readSystem(p: string, text: var): void {
        const parsed = text === null ? {} : parse(text, p);
        if (parsed === null)
            return;
        const files = Object.assign({}, systemFiles);
        files[p] = parsed;
        systemFiles = files;
        schedule();
    }

    // Merges once after the reads of this turn of the event loop (a reload
    // of every file warns once, not once per file)
    function schedule(): void {
        if (started)
            Qt.callLater(apply);
    }

    // Merges the layers into `values`, warning about each problem with the
    // file it is in
    function apply(): void {
        if (!started)
            return;
        let v = merge(defaults, {}, "", []);
        let below = "the default";
        for (const p of systemPaths) {
            const layer = systemFiles[p] ?? {};
            if (Object.keys(layer).length === 0)
                continue;
            v = mergeLayer(v, layer, p, below);
            below = "the system settings or the default";
        }
        values = mergeLayer(v, file, path, below);
        if (values.dock.sections.length > 0 && values.dock.items.length > 0)
            console.warn("settings: dock.items is ignored while dock.sections is set (dock.items is the old form of the dock)");
        if (values.theme.source === "palette" && values.theme.mode !== "auto")
            console.warn(`settings: theme.mode "${values.theme.mode}" has no effect with theme.source "palette" (the palette's own colours are used)`);
        for (const o of oldKeys) {
            if (valueAt(o.key) !== defaultAt(o.key))
                console.warn(`settings: ${o.key} is an old key, use ${o.use} (while it is set, it wins)`);
        }
    }

    function mergeLayer(base: var, layer: var, name: string, below: string): var {
        const found = [];
        const out = merge(base, layer, "", found);
        for (const p of found)
            console.warn(p.unknown ? `settings: unknown key ${p.key}, ignored (in ${name})` : `settings: ${p.key} ${p.text}; using ${below} (in ${name})`);
        return out;
    }

    FileView {
        id: view

        path: root.path
        // The first read (below) blocks, so the first frame already has the
        // file's values and the main output does not switch after start.
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            if (root.readUser(text()))
                root.schedule();
        }
        // Missing or deleted file: no user layer, without a warning
        onLoadFailed: {
            root.file = {};
            root.schedule();
        }
    }

    // One watched file per system path, read like the user's
    Variants {
        id: systemViews

        model: root.systemPaths

        FileView {
            required property string modelData

            path: modelData
            blockLoading: true
            watchChanges: true
            printErrors: false
            onFileChanged: reload()
            onLoaded: root.readSystem(modelData, text())
            onLoadFailed: root.readSystem(modelData, null)
        }
    }

    // The first read of every file (blocking), then the first merge
    function readAll(): void {
        view.text();
        for (const v of systemViews.instances)
            v.text();
        started = true;
        apply();
    }

    Component.onCompleted: readAll()

    // myelin ipc call settings reload
    // Re-reads every file, for changes the file watch misses (a replaced
    // symlink, a folder created after the shell started); the Nix modules
    // call it after a switch.
    IpcHandler {
        target: "settings"

        function reload(): void {
            view.reload();
            for (const v of systemViews.instances)
                v.reload();
        }
    }
}
