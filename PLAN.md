# Myelin: plan

A desktop shell in the style of Apple's Dynamic Island, for niri and Hyprland, built with quickshell.
The detailed requirements are in `requirements.md`; this file is the shape of the shell and what is
decided.

## Principle

- Generic: it runs on any machine. Everything specific to one machine or one person (monitor names, servers,
  VPN provider, colours, fonts, times) is a setting, set by the user's dotfile or Nix config, never in this
  repo. Built-in defaults are only a starting point (the fonts default to Adwaita Sans and Adwaita Mono,
  which come with the package; see "Fonts" under Decided).
- Behaviour is a setting too. Where the owner picks between ways something can work (how long a peek shows,
  queue or replace, how long history keeps things, Do-not-disturb), the pick is the default and the other
  ways stay selectable through settings.
- Every tool a feature uses comes with myelin: tools the shell runs itself are on its launcher's `PATH`
  (on Nix the package's own, elsewhere the distro package's dependencies), tools a launched program runs
  are installed system-wide (by the NixOS module, or as a distro package's dependencies). Only tools that must match the running
  system come from the system. Each is listed once, in the dependency table `packaging/deps.json` (its
  commands, the feature, required or optional, what goes without it, where it comes from: `source`
  `package`, `session` or `system`, its package on Nix, Arch, Debian and Ubuntu, Fedora); the Nix
  package, the NixOS module, the devShell, README's Dependencies, the AUR and Debian packages' lists
  (`packaging/distro.py`) and the shell's start-up check (`services/Tools.qml`: one warning per entry
  with a command missing, naming the feature; features ask it whether a command is there) all read it.
  Nix is one distribution among others.
- One floating panel, the island, on the main output (a setting, else the largest monitor). At rest it is a
  small notch at the top edge that reserves no space. When used it hovers over windows.
- Everything comes from the island: launcher, menus, notifications, media, … The same panel morphs into
  whatever is needed and shrinks back afterwards.
- Other outputs show only a small notch with their workspace dots: no bar, no keyboard, no reserved space (design
  v2.1: the pointer grows a dot, a click focuses its workspace, the wheel steps through them).
- Myelin replaces waybar, fuzzel, mako, swaybg, swayidle and swaylock, and owns the desktop's theme: it holds
  the colours and writes theme files that other apps include.

## Decided

- **Toolkit: quickshell (QML).** Has layer-shell, session lock, notification server, system tray with menus,
  MPRIS, PipeWire, multi-monitor, animations, IPC. amane (Rust) was considered and dropped: no tray,
  multi-monitor unchecked.
- **Compositors: niri and Hyprland**, both first-class, behind one small compositor layer: `services/Compositor.qml`
  with the backends `Niri.qml` (niri's IPC socket) and `HyprlandIpc.qml` (Quickshell.Hyprland; the keyboard
  layouts over Hyprland's request socket, `j/devices` and `switchxkblayout`, no hyprctl). The focused
  window's title comes from `ToplevelManager.activeToplevel` (Quickshell.Wayland), which needs no backend.
  Everything else uses Wayland protocols both support (layer-shell, ext-session-lock, ext-idle-notify).
- **Clean seams.** Each backend is its own component with a small, fixed interface the island uses, e.g.
  `modules/sound/Audio.qml`. Swapping a backend = replacing that one file.
- **Modules (owner, 2026-12-13).** A feature (its panel, services, settings, bar parts, peeks, IPC and
  tools) is one folder, `shell/modules/<name>/`, whose manifest `Module.qml` (a `ModuleSpec`, typed in
  `shell/registry/`) declares what it brings; adding or deleting the folder adds or removes the feature.
  Quickshell only makes a folder importable when a file it scans imports it, so `nix/modules/gen.py`
  (plain python3) writes the one list that does, `shell/generated/Modules.qml`: committed, rewritten by
  `nix run .#update-modules` and by the package build, checked by `modules-current`. It also writes
  `shell/generated/Panels.qml`, a typed instance of each module panel's view that IslandBody places,
  in a `Repeater` whose model is 1 while `<module>.enable` is true (the view exists only then),
  `shell/generated/PartViews.qml`, a Component of each module bar part (`ModuleSpec.barParts`, a
  `BarPartSpec` with `part: Qt.resolvedUrl("<Name>.qml")` beside the manifest, extending `BarPart`)
  by its name, null while `<module>.enable` is false, that BarView loads when the core has no part of
  that name (`registry/BarParts.qml` joins the modules' parts to the core's: the names the bar's
  zones take and their defaults; a part of a module that is off is a known name that takes no room; gen.py
  refuses a core part's name and one two modules bring),
  and `shell/generated/Mains.qml`, each module's runtime `Main.qml` (a `Scope` beside the manifest,
  found by its file: IPC handlers, Connections, its own windows) in a `LazyLoader` active while
  `<module>.enable` is true, the last child of `shell.qml`; the module's code that should stop
  when it is turned off lives there, so turning it off at run time removes its IPC targets and
  windows, `Panels.qml` its panel views and `PartViews.qml` its bar parts (none of these files is
  a singleton: Qt compiles every
  singleton of a folder it imports, and Settings imports `qs.generated`). Its services are
  singletons, created by the first file that reads one: a module off at start never creates them;
  one turned off at run time keeps those it created, still tracking (Audio's PipeWire objects, the
  MPRIS players, NetworkManager, BlueZ), until the shell restarts; one whose timers must stop with
  the module asks `Settings.moduleOn` itself (Brightness, Wallpapers, Clipboard's watcher). gen.py reads every IPC handler's `target`, which must be a
  string literal, and refuses one that two handlers declare, the core's and the modules' alike
  (Quickshell only warns and the second one does nothing), and one in any file of a module but
  its `Main.qml` (its services can live while it is off). Only these generated files
  import modules: the registry, the island, the lock screen, the services and `shell.qml`
  never do, a
  module imports another only when its manifest `needs` it, and a manifest imports only QtQuick,
  Quickshell and `qs.registry`, so the settings check loads it without the module's services
  (`modules-valid`). Modules are built and shipped with the shell; nothing is loaded from outside it.
  A module's gallery fixtures live in its `gallery/` folder, shipped too but loaded only in the gallery's
  copy (where they replace the module's files of the same name); gen.py and the lint leave them out. The
  flake checks `modules-none` and `modules-probe` boot the package's shell offscreen without any module
  and with a probe module added; each checks the IPC answers and the log. The first modules (2026-12-14): `vpn` and
  `server`, then `network` (Wi-Fi, Bluetooth, the pairing agent and its peek) and `media` (the MPRIS
  players), moved out of the core with their behaviour unchanged; `notifications` (the server, its peeks,
  view and history) too (2026-12-15); with it off at start the shell never takes the bus name.
  `power` (the session's actions and the power profile, 2026-12-16): off, the panel and its dock icon
  are gone and power-profiles-daemon is never asked; the battery stays core (`services/Battery.qml`),
  since the bar reads it. It also posts the low-battery notification (2026-12-17): critical, from "Battery",
  once per discharge of a laptop battery below `battery.low` (also when the shell starts so; a UPS never), again after AC; shell.qml creates it at
  start, so it needs neither the bar's part nor the panel; through `Bus.notify`, so only with the notifications
  module. No key of its own: muting the app "Battery" keeps it from peeking.
  `launcher` (the app search, the calculator and the command mode, 2026-12-17): off, its panel and dock icon
  are gone and the usage and command-history files are never read; `Launch` stays core (it also starts the
  links of notifications; every launch gets its scope); the clipboard's Esc follows `launcher.escape` only when it is there (else it clears first).
  `clipboard` (the clipboard history, its watcher and panel, 2026-12-17): off at start, its panel and dock icon
  are gone and the Clipboard service is never created, so no database is touched; turned off at run time,
  its watcher stops and its lists are not read again (another history tool can take over).
  `tray` (the status notifier items: the bar's `tray` part, the part that folds, the tray list and the
  `tray` IPC target, 2026-12-17): off at start, Tray is never created, so Quickshell's SystemTray never
  registers the shell with the session's tray and another bar's tray can take it; turned off at run time
  it stays registered until the shell restarts. The mic glyph lives in the tray part (it follows the tray
  wherever the user puts it), so it goes with the module.
- **Native code only where Quickshell has no API (owner, 2026-12-11): `plugin/`**, C++, public QtDBus/QtQml
  API only (and, for the keyboard, QtGui's Wayland native interface with wayland-client and xkbcommon), built
  by the top-level CMake (on Nix apart, `nix/plugin.nix`); the launcher puts it on `QML_IMPORT_PATH`. Three QML
  modules, each with one user: `Myelin.Bluez`, the Bluetooth pairing agent (`modules/network/Bluez.qml`): BlueZ asks an agent over D-Bus and
  waits for its answer; QML and Quickshell can't export such an object, and the agent must sit on the same
  system-bus connection as Quickshell.Bluetooth (BlueZ hands a pairing to the agent of the bus name that
  started it). `Myelin.Logind`, the logind session (`services/Lock.qml`): its Lock and Unlock signals,
  PrepareForSleep, LockedHint and a sleep delay lock (a file descriptor held over D-Bus); Quickshell 0.3.2 has
  no D-Bus API for these. `Myelin.Keyboard` (owner, 2026-12-17), Caps Lock for the lock screen
  (`services/Lock.qml`): Qt and Quickshell don't tell QML whether it is locked, so the plugin asks the seat Qt
  uses for a wl_keyboard of its own (one per process, shared by every instance, kept across a hot reload),
  reads only the keymap's Caps Lock modifier and the modifiers events (keys are never read), and stays
  unavailable without Wayland. niri sends enter and modifiers to every wl_keyboard of the focused client;
  Hyprland may send none to a keyboard created while focused, so Caps Lock reads off until the next modifier
  change there (owner to check). Everything else stays QML.
- **Packaging (owner, 2026-12-13): one generic install, Nix builds through it.** The top-level
  `CMakeLists.txt` installs the shell to `share/myelin` (its generated files written afresh in the build
  folder, never in the source tree), the plugin to Qt's own QML folder (`QT6_INSTALL_QML` under the
  prefix), `share/myelin/fonts.conf` (with the Adwaita fonts copied to `share/myelin/fonts` when
  `MYELIN_FONTS_DIR` names them), the launcher `bin/myelin` and the systemd user unit. The launcher is one
  POSIX sh template, `packaging/myelin.in`, for every install: it saves `MYELIN_ORIG_*`, sets
  `QS_CONFIG_PATH` and `FONTCONFIG_FILE`, prefixes `PATH` and `QT_PLUGIN_PATH` with what the install
  brings (nothing off Nix: the distro's packages) and `QML_IMPORT_PATH` with the plugin folder (always,
  one code path), each entry moved to the front like makeWrapper's `--prefix`, and execs quickshell.
  Paths are absolute and fixed when configuring (`CMAKE_INSTALL_FULL_*`, the prefix from
  `CMAKE_INSTALL_PREFIX`, not `cmake --install --prefix`). `nix/package.nix` is that install with the
  plugin built apart (`nix/plugin.nix`) and nixpkgs' quickshell, tools, Qt plugins and fonts named in
  place. Packages depend on the distro's Quickshell and Qt; a distro without them is out of reach (no
  bundled Quickshell). Off NixOS no D-Bus activation file for the notification name is installed (it
  would compete with mako's or dunst's); the NixOS module keeps its own. Channels besides Nix: the AUR
  (`myelin` from the release tarball, `myelin-git`) and a Debian package for the Open Build Service
  (`packaging/obs/`: a plain `debian/` folder, `myelin.dsc` and a `_service` that downloads the
  release and the fonts); an RPM spec waits until Fedora or openSUSE ship a recent enough Quickshell.
  Their dependency lists come from the table (the Quickshell floor is the table's `min`, no upper bound),
  the version from `VERSION`; they bundle the adwaita-fonts release nixpkgs has (a flake check compares).
- **Settings: one schema, JSON.** Layers, later wins: built-in defaults < the system files
  (`$XDG_CONFIG_DIRS/myelin/settings.json`, else `/etc/xdg/myelin/settings.json`) < the user's file
  (`~/.config/myelin/settings.json`) < the settings page's changes, `overrides.json` in the state folder
  (`~/.local/state/myelin/`; a settings object nested like the files, only the keys the page changed). Objects merge,
  other values replace; a bad value falls back to the layers below; a broken file keeps its last good parse.
  Each file reloads on change; `myelin ipc call settings reload` re-reads all. The page never writes into
  the files (they may be read-only Nix store links); it writes only overrides.json (`settings set/reset`
  over IPC too): checked like a file's value, a value equal to the files' removes the key, written whole
  and atomically after a short pause, never over a broken file. `settings.overrides: false` in a settings file ignores
  overrides.json as a whole (what is declared is what runs) and makes the page read-only (owner, 2026-12-17);
  keys marked `fileOnly` (`settings.enable`, `settings.overrides`) are read from the files only, so the
  overrides can't lock the page out. The schema is the core's keys
  (`registry/CoreSettings.qml`) plus each module's (`ModuleSpec.settings`), each a `Key`: default,
  rule and docs of one key together, joined by `Settings.schema`: a module owns the
  first words it names (`prefixes`) and `bar.<its bar part>.*`, never a core key's or another module's, and gets `<name>.enable` derived (on unless it
  declares the key itself); a module key that breaks this is left out with a warning (the Nix check
  fails). A list of ids (an `among` rule: views, bar parts) leaves out a name none has, one warning per
  name, and keeps the rest: removing a module never resets a user's bar or dock, and never fails the Nix
  check. Its own keys left in a file are unknown keys, like a typo (a warning, and the Nix check fails):
  removing a module means removing its keys too. A key's description is its `doc` and nothing else, its name on the settings page its `label`; docs.py fails on a key without either. README's key reference and its defaults are generated
  from the keys (`nix/settings-check/docs.py`, which runs them offscreen; `nix run
  .#update-settings-docs`, checked by `settings-docs-current`).
- **Removed keys before the first release (owner, 2026-12-16).** Until the first release a settings key
  that is removed or renamed is removed outright, with no old key kept for it: a file that still names
  it gets an unknown-key warning (and the Nix check fails); a review of all settings
  comes with the settings page.
- **Settings from Nix (owner, 2026-12-11): freeform, checked at build time.** `programs.myelin.settings` is
  one free attribute set (`pkgs.formats.json`), not a Nix option per key: the settings keep changing in the
  design rounds, and a second schema would have to follow. The build runs myelin's own check instead
  (`nix/settings-check.nix`: the package's quickshell runs `Settings.problems()` offscreen) and fails on an
  unknown key or a bad value; `Settings.warnings()` (names left out of id lists) only prints. Both
  modules: the NixOS module writes the system file (a copy, mode 0444; a settings-only switch reloads
  the unit), the home-manager module (`homeModules.default`) the user's file (its activation calls the
  reload).
- **Optional modules, off by default:** VPN and Server, the modules
  `shell/modules/vpn` and `shell/modules/server`; their views and dock icons show only with `vpn.enable` /
  `server.enable` (off: since 2026-12-11 they are gone with an empty settings file). The VPN's sources
  (2026-12-17): NetworkManager's VPN profiles (nmcli), Tailscale and a command of the user's printing
  waybar's JSON (`vpn.command.*`); see "VPN". Server's sources (2026-12-17): this machine (/proc,
  df, systemctl), Prometheus, node_exporter, Glances, Uptime Kuma and a status command of the user's;
  see "Server".
- **Configurability, round 1 (2026-12-11):** the bar's zones and parts (`bar.left/center/right`), the synth
  (`bar.synth`, off: no cava), the clock's formats (`clock.*`), the dock's icons and order
  (`dock.sections`), hidden tray items (`tray.hide`), hover opening and its delays
  (`island.hover.*`) and the low-battery threshold (`battery.low`) are settings; the defaults are the look
  before. Theme sizes and timings come in a later round.
- **The look: GNOME's by default.** Adwaita Sans, section labels as sentence-case bold headings
  (`theme.labels`), a hairline between bar and dock (`island.separator`), Adwaita's popover shadow with
  a 1 px dark outline; the colour set is `theme.source` (`"gnome"`: libadwaita's colours in GNOME's
  style with GNOME's accent; `"palette"`: the palette and the classic shadow) and `theme.mode`. The
  earlier look stays as option values (README, "the classic look").
- **Colours from GNOME, live (owner, 2026-12-13).** `services/GnomeTheme.qml` reads
  `org.gnome.desktop.interface` `color-scheme` and `accent-color` with the `dconf` tool (on the
  shell's `PATH`: on Nix the launcher's, elsewhere the system's): `dconf read` when the source turns on,
  `dconf watch` while it is on. Not gsettings (it needs the schemas and GIO's dconf module where the
  shell runs) and not the
  xdg-desktop-portal Settings interface (it needs a running portal): dconf reads the user's database
  itself and needs no GNOME session. Unset `color-scheme` is dark (a box that never ran GNOME),
  `"default"` and `"prefer-light"` light (GNOME's meaning), `theme.mode` overrides; an unset or
  unknown accent is blue. The values are libadwaita 1.10's, not the design's hex (its status colours
  come from an older libadwaita): dark surface `#2e2e32` (header bar), sunken `#252529` (secondary
  sidebar backdrop); light `#ffffff` and `#f3f3f5`; the accent fills, its standalone colour (OKLab
  lightness clamped like `adw_rgba_to_standalone`, `theme/Oklab.js`, which the theme generator
  reuses) colours text, glyphs, lines and dots (`accentInk`), and good, warn and bad are the
  standalone success, warning and error colours. README "Colour roles" has the table.
- **Fonts:** the island's text uses `fonts.ui` (Adwaita Sans); `fonts.mono` (Adwaita Mono) only code,
  commands and keys (the launcher's command and calculator rows, key hints). Numbers that change
  (the clock, percentages, counts, times) have tabular digits (`Label.tabular`), so they don't jitter.
  The install brings adwaita-fonts for the shell only: its launcher sets `FONTCONFIG_FILE` to a
  fonts.conf of its own (`share/myelin/fonts.conf`) that includes `/etc/fonts/fonts.conf` (the user's
  fonts and settings) and adds the fonts' folder; launched apps get the session's value back. Not a QML FontLoader (it
  registers only a file's first face, so the variable Adwaita Sans' bold would be faked) and not
  nixpkgs' makeFontsConf (it leaves out `/etc/fonts`, the user's fonts).
- Sizes and motion come from the design draft and live in `shell/theme/Theme.qml`.
- **No media peek.** A peek on a track change was built and dropped (owner, 2026-12-10): not even worth an
  option, an exception to "behaviour is a setting". The media state shows the track.
- **Clipboard history like Windows' (owner, 2026-12-11):** the history lasts for the session (RAM, gone at
  logout; `clipboard.history: "persistent"` keeps it on disk), pinned entries persist. Myelin runs the
  watcher itself; picking an entry pastes it (copy-only is a setting); images are kept with thumbnails.
  Password manager copies can't be blocked in general, so the shell skips what is marked secret and makes
  programs' "clear clipboard" work: a clear removes that program's copy from the history.
  Owner, 2026-12-13: an entry is at most cliphist's own limit (5 MB; stock cliphist everywhere, no patched
  build), a bigger image stays as an "Image too large" row; `clipboard.max` (100) entries at most;
  unpinning an entry the history no longer has puts it back on top of the history.
  The look (owner, 2026-12-13): each row shows its kind; only the selected row opens (the pointer never
  selects, so only the keys and the first row on open do); the image too large to keep is a muted row with
  only its glyph and "Image too large" (owner, 2026-12-13: no type or size); the trash in the field clears
  in two steps; no footer, count or pinned marker. The keys (owner, 2026-12-13): Delete removes the entry,
  Esc follows `launcher.escape`, F1 and `?` show the keys.
- **Wallpaper drawn by the shell (owner, 2026-12-11):** no swaybg; a background layer surface per monitor.
  Picker: no rotation. Design v2.1 (2026-12-15): a strip; each monitor its own image
  (`wallpaper.perScreen` on; `false` sets every monitor at once, the earlier default). The other way is a
  setting: `wallpaper.rotate` (timed, login). Moving sets the image (owner, 2026-12-15): each move, after
  a short pause, on the chosen monitor, on "All screens" every monitor; Enter and Esc only close. The
  earlier way (moving previews with `wallpaper.preview`, Enter keeps, Esc puts back) is
  `wallpaper.confirm: true`. The picker opens on "All screens" (owner, 2026-12-15); the island's monitor is
  `wallpaper.openOn: "island"`. An upright monitor's frames are the landscape ones turned (owner,
  2026-12-15): the long side as wide as a landscape frame.
- **Brightness keys call myelin (owner, 2026-12-11):** `myelin ipc call brightness up|down|kbdUp|kbdDown`
  sets the level and peeks; no brightnessctl. External monitors over DDC/CI (ddcutil) are included, a
  slider each; the keyboard light too. Keys change the focused output's display (design v2.1: the one under
  the pointer, which niri can't tell; `display.keys: "all"` every display; with the panel's Linked on the
  others follow it); the panel's curve is exponential like `brightnessctl -e` (`display.exponent`; 1:
  linear), never below `display.min`. Changes made elsewhere move the sliders, never peek.
- **Volume keys call myelin (design v2.1):** `myelin ipc call volume up|down|set|mute` in the sound
  module's `Main.qml` changes the default output through Audio's setters: `sound.step` per key, landing
  on its multiples as the sliders do (`lib/Steps`), capped at `sound.max`; the change peeks through
  Audio's `adjusted`, a key that changes nothing peeks the level as it is. No wpctl.
- **Design v2 (owner, 2026-12-12)**, from the designer's v2 pages, built in phases (foundation first).
  Where it conflicts with earlier choices: a pinned panel still closes `island.closeDelay` after
  the pointer leaves (the design's "a click- or key-opened panel never closes on leave" becomes a
  setting, `island.closeDelay: 0`; the hover-opened bar takes the design's hover intent, 120/350 ms); the wallpaper
  applied on Enter (the desktop showing the selection before, `wallpaper.preview`), now
  `wallpaper.confirm: true` (moving sets it by default, see Wallpaper drawn by the shell); the bar gains clicks (battery opens
  Power, `+n` the tray list, the layout name switches on a click or scroll).
- **Clipboard paste key (owner, 2026-12-13):** a paste sends Shift+Insert (`clipboard.pasteKeys`
  `"shift-insert"`), which works in terminals and other programs alike. Since many terminals (Alacritty,
  foot, kitty, wezterm) paste the PRIMARY selection on it, the entry goes on PRIMARY too, but only when
  Shift+Insert is about to be sent: not for a copy-only pick, not for the other keys (`"auto"`: Ctrl+V,
  Ctrl+Shift+V in terminals; `"ctrl-v"`; `"ctrl-shift-v"`). When PRIMARY can't be set the paste sends the
  `"auto"` keys instead, never Shift+Insert over an older PRIMARY.
  With no window to paste into it only copies; that is decided from the focus before the island opened
  (the island holding the keyboard hides the focused window).
- **Colours by role (design).** Views use only `Theme`'s colour roles, filled from libadwaita's
  colours (`theme.source` `"gnome"`) or mapped by hand from the palette (`"palette"`) until a
  generator computes them (README "Colour roles"). The accent is two roles: `accent` for fills
  (switches, slider and progress fills, primary buttons, badges, the active workspace; anything
  carrying `inkOnAccent`) and `accentInk` for text, glyphs, lines and dots alone on a surface; the
  selected segment of a toggle group stays `selection` grey. No role is named `on…` (a QML
  property `onFoo` beside `foo` reads as a handler and stays black).
- **Icons: Lucide, converted to paths at build time (design).** Every glyph the island draws is a
  Lucide icon (ISC); app and tray icons stay from the icon theme. nixpkgs has no lucide-static
  (only the font); Qt's VectorImage/svgtoqml and IconImage can't recolour an icon at draw time.
  So `nix/icons.nix` fetches lucide-static from npm (a release at least two weeks old) and
  `nix/icons/gen.py` (svgelements) turns each listed icon into one SVG path; `widgets/Icon.qml`
  strokes it with Shape/PathSvg in a role colour: sharp at any scale, no shader, no new Qt module.
  The generated `shell/theme/Icons.qml` is committed (no build step for `quickshell -p shell`,
  the lint, the gallery); the flake check `icons-current` catches drift.
- **Five layers (design).** Theme (roles, sizes, motion, icons; with the primitives in
  `shell/widgets/`: Icon, Label, ScrollingLabel, Hairline, Picture, Swatch; beside it `shell/lib/`, small
  libraries that import only QtQuick, QtQml and Quickshell modules: Format, Markup, Log, Paths, StateFile, Job,
  Supervised, Nmcli, RowFocus, Reveal, Steps, WheelSteps) -> controls (`shell/controls/`:
  Button with a `kind`, IconButton, Segmented, Chip, Switch, Slider, Stepper, Field, Tile) -> patterns
  (`shell/patterns/`: ItemRow, LevelRow, Section, EmptyState, ScrollFade, HoverSelect, KeyHelp, ListBox) -> the island's shell ->
  views. Each layer uses only the ones above it; a variant is a property, never a second file.
  Views compose and set no colours, sizes or animations of their own (every size is a Theme
  token). Controls grab their own press (TapHandler WithinBounds), so rows
  don't check where a click landed. KeyHelp lists a panel's keys (F1, `?`) from one list the panel
  declares, which also follows the settings that change the keys. Keyboard focus shows as the accent
  ring (`FocusRing`) only when it came from the keys; Slider (Left and Right) and Chip (Enter, Space) take
  it; a view gives it to them.
- **One view registry (design).** `shell/registry/Views.qml` lists the island's views (id, title,
  dock icon, group, the setting that turns each on); IslandState's modes and on/off checks, the dock's
  icons, the IPC (`island open`, `island views`) and the names `dock.sections` takes come from it; its `groups` are the default dock's sections, in the
  design's order (find, connect, listen, look, system: the dock order changed with it, wallpaper and
  media moved; owner 2026-12-12). A view with group `""` is in no default section (the tray module's
  list: a user can still dock it), one with enable `""` is always on. The modules' panels (`ModuleSpec.panels`) join
  the core's views, on with their module (`<module>.enable`), sorted by group, `order`, then as listed; a
  panel whose id is taken, whose group is unknown or that has no title or icon is left out with an
  `island:` warning. It imports only QtQuick, Quickshell and `qs.generated` (Settings reads it, also in
  the Nix settings check). A core view is a static instance in IslandBody (the settings page, on with
  `settings.enable`);
  a module's panel is an instance in `generated/Panels.qml` while its module is on; IslandBody finds
  both by `viewId` (the
  first view of an id wins). What a dock icon shows of its state (`dockLive`) and whether a view has one
  (`docked`) are properties of the view (`PanelView`).
- **Sizes by kind (design "Units").** `Theme.unit` is `fonts.size` (12): sizes that hold text are
  multiples of it (bar 3u, dock item 1.85u, rows, panel width 40u..50u, peeks). Radii, gaps, borders and
  insets are logical px (radii times `island.radius`). Limits are fractions of the island's output, which
  Island.qml hands to Theme (`outputWidth`/`outputHeight`): bar <= 60 % of the width (the tray
  folds into `+n` to keep it; other parts too wide still widen it), panel content <= 55 % of the height, peeks <= 40 % of the width. The panel is
  clamp(480, 0.9 x bar, 600) (in design px, before `island.scale`), never wider than the bar, and keeps its width while panels switch.
  `island.scale` (default 1.15, the GNOME look: Adwaita's 39 px rows and 14 px text) multiplies the
  sizes and the font size on top of the output's scale, through one helper (`Theme.px`, whole px)
  applied once to each size written as a number or in units, never to one made of other sizes. The
  output's fractions are not scaled; the side notches and the rest notch keep their sizes (the edge fillets
  scale: peeks share them). The lock screen is in font units times `island.scale` (design v2.1, 2026-12-17).
- **Dock sections as a list (owner, 2026-12-12).** `dock.sections` is a list of `{ name, items }`, not the
  design's `"dock": { "find": [...] }` object: lists keep their order through the settings merge and Nix's
  JSON, objects don't, and `dock` keeps room for `dock.media` / `dock.badges`.

## How the island works

- One overlay layer surface per main output, exclusive zone 0 (reserving space was tried and dropped: even a
  thin strip gets in the way of browser tabs), the output's full width and as tall as the largest state
  (bar, dock, the tallest panel, shadow room), transparent elsewhere.
- Input mask = the visible island only (nothing while hidden over a fullscreen window, see "Fullscreen", or
  while a panel lends the keyboard, see "Keyboard"). At rest, during a peek and while the bar is hover-opened, clicks
  elsewhere reach the windows below; while a state is pinned, the click catcher (below) takes them.
- The morph is animated inside the surface; the surface itself does not resize per frame.
- **Motion (design).** The shape retargets, never restarts: Behaviors in `IslandBody` whose duration
  and curve come from `IslandState.motion`, the kind of the change (open 200 OutQuart, close 150
  OutCubic, panel switch 180, peek 180, then resize 120 OutCubic), which `IslandState.go()` sets before
  the mode. Content fades in from 60 ms during the morph (out 60 linear), rising 4 px, or on a panel
  switch sliding 12 px by the dock's order; a peek replacing one of the same size cross-fades in place
  (motion "swap", 110 ms both at once, see "Peek swap"); the tab slides only on a switch; a panel's
  height follows its list as it filters (resizeDuration, retargeted on every key). Tokens in `Theme`, with `island.motion` (full, reduced, off) and `island.speed`
  (divides) folded in.
- Opened by: a compositor keybind → quickshell IPC (`island open <state>`, `island toggle`), a dock icon (every
  state that is on has one), hovering the top edge (the bar; `island.hover.open`), events (a peek). A state
  that is off (a module's `<module>.enable`) opens by none of them and closes when turned off. The bar's free space takes no clicks, only its
  parts: a workspace dot focuses its workspace and the wheel over the dots' zone steps to the previous or
  next one (120 per notch, 150 ms apart), the keyboard layout's name switches to the next layout on a click
  and to the next or previous one on the wheel (the same notches), tray icons take their own clicks and
  wheel, `+n` opens the tray list, the battery opens Power.
- **Pinned vs hover-opened.** A state opened on purpose (IPC, a dock click, a click on a peek, a
  Bluetooth pairing request that opens the network view) is pinned. Hovering the top edge opens the bar unpinned: it takes no keyboard and
  closes 350 ms (`island.hover.leave`) after the pointer leaves the island (bar, dock and an open
  panel count as one area); it opens 120 ms (`island.hover.delay`) after the pointer reached the notch. A dock click on a hover-opened bar pins; `toggle` pins a hover-opened
  bar or a peek as the bar, and closes anything pinned.
- **Auto-close.** A pinned state closes `island.closeDelay` (setting, 3 s) after the pointer is off the
  island, unless a text field is open (launcher, clipboard search, Wi-Fi password and join form, pairing code),
  a Bluetooth pairing prompt waits (a peek source's `holdsIsland`), a tray menu is open, or the panel lends the keyboard
  (see "Keyboard"). Opened by keybind with the pointer elsewhere, the
  time runs from the start; switching to another state restarts it; the pointer on the island stops it.
  `island.closeDelay: 0` is the design's rule: a pinned state never closes on leave (Escape, a click
  outside or its action done close it).
- **Outside click.** Neither compositor tells a layer surface about clicks elsewhere (Hyprland's focus grab is
  Hyprland-only, niri gives on-demand focus only on a click). So while a state is pinned, a transparent
  overlay surface per monitor (`ClickCatcher`, namespace `myelin-catcher`) catches clicks; the main monitor's
  has a hole where the island is. A click on it closes the island and does not reach the window below.
  Unmapped when nothing is pinned, so it costs nothing at rest or over a fullscreen app, and while the panel
  lends the keyboard (the chooser would get no click). While a tray menu is open it lets the island stay.
- **Keyboard.** Off at rest, during a peek and while hover-opened; exclusive while a state is pinned (or a
  text field is open). niri and Hyprland binds still fire. A panel lends it to a window it opened
  (`IslandView.lendsKeyboard`, read through `IslandBody`: the network view's file chooser): the island then
  takes none and steps out of that window's way, which may open under it: nothing drawn (opacity 0, so a
  form's field keeps its focus), an empty input mask, no click catcher, no auto-close; the surface stays
  mapped and IslandState doesn't change, so the panel shows again as it was when the window closes.
  Escape closes the island: text fields take their own
  Escape first (the Wi-Fi password field closes itself, the next Escape closes the island). With a panel
  open, Ctrl+Tab / Ctrl+Shift+Tab step to the next or previous panel in the dock's order, wrapping (fields
  and views pass them on; the launcher's Tab stays its mode switch); scrolling over the dock steps the same
  way, one per wheel notch with a 150 ms gap, stopping at the ends. niri gives
  exclusive focus only on the focused output, so an IPC open moves the focus to the island's monitor when
  another one has it (`Compositor.focusOutput`) and remembers that output. `island/Focus.qml` holds the way
  there and back: `Focus.open`/`toggle` pin through IslandState and then move the focus, `Focus.island()`
  moves it after a pin made elsewhere; Focus never pins on its own. When the pinned state ends (any
  way), `Compositor.restoreFocus` moves the focus back there; the
  compositor focuses that output's active window, which nothing could change while the island had the
  keyboard. The request goes out at once, from the close itself: niri moves the focus as soon as it reads
  it, before the island's surface commits giving up the keyboard, so the island's monitor never shows a
  focused window in between. Not after a click on another monitor (niri focused that one before the click
  reached the shell; its `ClickCatcher` emits `closing` and the way back is dropped), when the focus
  left the island's monitor meanwhile (a bind), or when the output is gone. `Compositor.restoreTarget` is
  set until the focus arrived (or 1 s passed); a clipboard paste waits for it. The launcher closes the
  island before it launches, so the new window opens on the restored output (niri places it on the
  focused one). Hyprland's `focusmonitor` is assumed to act the same (untested).
- **Scroll ahead (owner, 2026-12-17).** A list the keys move through (launcher, clipboard, notifications,
  the sound panel's apps) scrolls before the selection reaches its edge: `Theme.scrollAhead` (1.5) of its
  rows stay in view past the selected one, above and below alike; a list too short for that gets less, and
  the selected row always shows whole. One helper does it (`lib/Reveal`). Only a move key scrolls so: the
  pointer, the wheel, a click, a peek click and a refresh don't, and a typed query still starts at the top.
- **Peek.** An event shows a compact one-row view of only what changed, for a few seconds (`peek.hold.level`,
  `peek.hold.status`; a notification's from `notifications.timeout`, a critical one stays until clicked, a
  pairing request until answered), then closes: a volume or mute change of the default sink (not the first
  value, a sink switch or a PipeWire restart), a brightness or keyboard light key (IPC `brightness`, not
  changes made elsewhere), a status change (`Audio.switched`: the default output became another device;
  `Compositor.layoutSwitched` with more than one layout), a new notification (queued, see
  "Notifications"), a Bluetooth pairing request (see "Pairing peek"). Only over the
  rest notch, never over something open; the pointer on it holds it (its time restarts when the pointer
  leaves), a click opens the full state (sound, notifications: with that entry selected) pinned; on a notification with actions it
  runs the default one instead (`peek.click: "action"`), one without actions opens what its
  `notifications.clickOpens` rule names (default: niri's screenshot notification opens the clipboard while its module is on), and
  a right-click dismisses. Scrolling up (one notch, `WheelHandler` angle summed to 120; the physical
  direction: `WheelEvent.inverted` undoes natural scrolling) or a middle click ends it as "dismissed" (the
  notification stays in the history); scrolling down does nothing. IPC `island dismissPeek` ends a peek,
  the notification stays in the history.
- **Peek look** (`PeekView`, design "One shape, one slot"). Level peeks: `LevelRow` (icon, the `Slider`
  control, value) shown but disabled, so a click reaches the peek; a repeat key moves the fill over
  `Theme.quickDuration` (`Track.animated`, only once the view is fully in). Wide peeks (notification,
  summary): lead (`NotificationIcon`: picture with rounded corners, else the theme icon, else a glyph by
  app name: battery, Bluetooth, bell), two lines, right slot (progress `Track`, `+n` `Pill` = the queue's
  length, or under the pointer the first two actions as `Button`s, default primary, empty label "Open";
  buttons grab the press, so the peek's own click never fires under them). `PeekView` draws the frame;
  the notifications module's contents `NotificationPeek.qml` and `SummaryPeek.qml` (`PeekContent`) give the lead,
  the lines and the right slot, and take the notification's click and right-click. Passing over takes no focus and
  never changes the size. Status peeks (`PeekSpec.shape` "status": output, layout) are level-sized:
  `LevelRow` with `text` in place of the slider and `valueText` ("WH-1000XM4" / "now playing here",
  "Keyboard layout" / the layout's name). A level or status kind's `PeekSpec.present` turns its event's
  data (facts: `{ level, muted }`, `{ name, headphones }`) into the look (`PeekSpec.qml` lists its fields);
  `PeekView` has no per-kind code, and `Peeks` warns once about an icon name that
  `Icons` lacks. The pairing peek is wide (its content `PairingPeek`, see "Peek sources"): the
  Bluetooth glyph, title and code read live from `Bluez` (empty once the request ended, while it fades out),
  the code spaced in threes with the digits typed on the device in `Theme.accentInk` (styled text),
  `PairAnswers` in the right slot.
- **Peek swap.** `IslandBody` has two `PeekView`s; `IslandState.peekSlot` names the one in use, and a view
  follows `peekKind`/`peekData` only while its slot is in use (it keeps its content while it fades out). A
  peek over a peek: a repeat of the same level key updates in place; any other goes to the other view,
  after `go("peek", swap)` set the motion: `"swap"` when both are as wide (`IslandState.widePeeks`), and
  `IslandView` then cross-fades both views at once over `Theme.crossFadeDuration` without rise or delay;
  else `"peek"` and the shape morphs.
- **Summary peek.** At the notifications' turn at rest (`NotificationSource.turn`), more non-critical entries waiting than
  `peek.collapse` (3; 0 = never; never under `notifications.popups: "replace"`) peek as one "summary"
  peek instead of the best one. It doesn't take them off the queue (`NotificationPeeks.collapsible`, counted
  live; with `newest` and a notification's kind, `kindOf`, read by the summary's content and
  `NotificationSource`), peeks as long as its newest would, and ends through `NotificationSource.summaryDone`:
  "replaced"/"opened" keep them waiting and its remaining time (`summaryLeft`, reset once too few are left);
  timeout, dismissed (scroll up, middle or right click, IPC) and clicked unqueue them (history only; a click opens notifications, whose `markSeen` empties
  the queue). A critical pushes it aside; with nothing left to stand for it ends.
- **Which peek, when: one selector.** `island/Peeks.qml` holds the rules; IslandState shows a peek and
  times it, `Notifications` keeps the queue (with Do not disturb, mutes, stack tags, at most 32), the peek
  sources keep theirs (the queue's is the notifications module's `NotificationSource.qml`, made in its
  `Main.qml`), shell.qml and the
  modules' `Main.qml` feed the events in. Priority: a key (volume, brightness, keyboard light)
  shows at once over any peek and never waits (dropped when it can't show); then critical, normal, low
  notifications, each in arrival order.
  A higher one pushes the one showing aside: `IslandState.endPeek` measures the time it had left (the whole
  time while the pointer held it, at least 1 s) and `peekEnded` carries it; `Notifications.peekDone` puts
  the entry back at the queue's front with it (`NotificationEntry.remaining`, not saved), and its next peek
  shows that long. The design ranks a critical notification above a key; a key the user just pressed still
  shows over it; the critical one comes back after. Ranks (`Peeks.priorities`, which a `PeekSpec.rank`
  names): level 0, prompt 1 (a request waiting for an answer), critical 2, status 3, normal 4, low 5. A
  status change (`Peeks.status`) never waits: it shows at rest or over a level, status, normal or low peek
  (a notification goes back to the queue), else it is dropped.
- **Peek sources.** A peek that waits for its turn (the notification queue's too) comes from a source
  (`island/PeekSource.qml`, not a singleton): it registers itself with `Peeks.sources` while it exists
  (a new list on every change) and takes its peek with it when it goes (`Peeks.removeSource`: "dismissed").
  It gives `kinds`, `bestRank` (the rank of its peek waiting, -1 none), `next()` (`{kind, data, duration,
  first}` for `IslandState.peek`), `holdsIsland` (a pinned island doesn't close on its own meanwhile:
  `Peeks.holdsIsland`) and handles `ended` (its kinds' `IslandState.peekEnded`). `Peeks.pick` gives the
  turn to the source with the lowest `bestRank` (the first registered of the same rank) whose `mayShow()`
  holds, and calls its `turn()`; with none while a peek shows, the source of the peek's kind gets `turn()`
  (a summary with nothing left ends). Every trigger (a source's change, the island back at rest, the
  pointer leaving a peek, a fullscreen window coming or going) calls `Peeks.pickLater`, one `Qt.callLater`,
  so the triggers of one moment pick once. The defaults read the kind's `PeekSpec`: `rankOf(kind, data)`
  (what `Peeks.shownPriority` asks the source of the peek showing; a level or status peek has no source and
  takes its spec's rank) is the spec's rank; `mayShow()` is the fullscreen rule for `next()`'s kind
  (`PeekSpec.fullscreen`, a class of `peek.fullscreen`; `"always"`: whatever it says); `turn()` shows
  `next()` at rest or over a peek ranked below it, never over a peek the pointer holds
  (`IslandState.peekHeld`; Peeks picks again when it turns false). `NotificationSource` gives its own:
  `rankOf` by the notification's kind (the spec's rank, normal, for the summary and a gone notification),
  `mayShow` true (`best()` takes only the ones that may show over a fullscreen window, by their own kind),
  `turn` the queue's rules (the summary, push-aside by priority, `notifications.popups` "replace"; the
  pointer holding the peek doesn't hold it back). Do not disturb doesn't hold the pairing request back.
  Its kinds are `PeekSpec`s, the modules' `ModuleSpec.peeks` (`registry/PeekKinds.qml` lists
  them after its `core` ones: notification, summary, layout): `IslandState.levelPeeks`,
  `widePeeks` and `peekTargets` take the level and wide kinds and `opens` from there, `Peeks` a kind's
  rank and its fullscreen class (`Peeks.level`/`status` too; a level kind holds `peek.hold.level`;
  notification and summary have no fullscreen class,
  their source decides). A wide
  kind's `content` (a `PeekContent`, whose file lists its members) is loaded by `PeekView` into its right
  slot (a synchronous Loader cast `as PeekContent`, left out of the row unless `present` and `slotShown`:
  an empty one would still take a spacing); the frame hands it the peek's data and the pointer, a click
  (it returns true when it handled it, else the frame opens the spec's `opens`) and a right-click, draws
  the lead and the two lines from it and keeps the arming: content that `takesClicks` is disabled (and the peek's own click ignored) until the
  view has been fully in for its `armDelay` with the same `armKey` (`PeekView.armedFor`), so a click aimed
  at a notification's action buttons, which sit in the same right slot of a same-size swap, never lands on
  its controls. gen.py checks that a manifest's `content` is `Qt.resolvedUrl("<Name>.qml")` of a file
  beside it.
- **Pairing peek.** The network module's `PairingSource.qml` (one in its `Main.qml`, while the module and
  `bluetooth.enable` are on; the gallery's shell has none, so its fixture requests peek only by its steps) is the live Bluez request as the source of kind `pairing`
  (rank prompt, opens network, fullscreen `"critical"`): requests (every kind but `PairKinds.entry`
  passkey/pin; `PairKinds.display` displayPasskey/displayPin only show a code; `PairKinds.js`) peek
  with the island at rest or over any notification or status peek (a critical one too: it goes back to
  the queue and comes back after), after a level peek ends. Its content, `PairingPeek.qml`, arms on
  the request kind and device after 500 ms (Allow on authorize also trusts the device). Time: 0 (until
  answered), the display kinds `cap` (60 s: nothing to answer, BlueZ never ends them). Also in DnD; over a
  fullscreen window like a critical notification (`"quiet"` and `"all"`; under `"none"` it waits until the
  window is gone). On `Bluez.onRequestKindChanged`: "" ends the peek; a kind answered on the
  peek with the island at rest or peeking picks; passkey/pin (typing needs the keyboard) and any request
  with the bar or a panel open open the network view as before. On `ended`: a timeout (the cap) or a
  dismiss (scroll up, middle or right click, IPC) ends it for that request (`done`, reset by the next
  request change); pushed aside, opened over or clicked (opens network) it comes back once the island is at
  rest while the request is open. It holds the island while any request is open. The buttons
  (`PairAnswers.qml`, also the network view's) call `Bluez.accept/reject/submit`; the agent clears
  the request at once, which ends the peek.
- **Output switched.** `Audio.switched(name, headphones)`: the default sink settled (`settleTime` 500 ms
  without a change) on another node than the one settled before, while that one still exists
  (`Pipewire.nodes`). Quiet whenever the node before is gone: a device that left; a Bluetooth profile switch
  (PipeWire makes the device's sink anew; Quickshell 0.3.2 nulls the default sink when its node is
  destroyed, and the settle time hides WirePlumber passing another sink meanwhile); a PipeWire restart
  (`PwConnection::onFatalError` -> `PwDefaultTracker::reset()` nulls the sink, `PwRegistry::reset()`
  destroys every node). An output picked with `setDefaultSink` is quiet (`picked`). Headphones:
  `device.form-factor` headphone or headset.
- **Nothing peeks while the bar or a panel is open.** A notification goes to the history (the bell's badge
  pulses on `Notifications.arrived`); opening the island sends the waiting ones and one on the peek to the
  history too; critical ones still peek after. Mechanism: `NotificationSource` binds `Notifications.routeToHistory`
  to its own `routeToHistory`, which the service's `mayPeek()` reads (it also covers `peek.notifications:
  false`); turning it on drops the waiting non-critical ones like turning Do not disturb on does. `peek.whileOpen:
  "after"` keeps them waiting and peeks them once the island closes. Do not disturb still silences
  notifications only.
- **Fullscreen.** A fullscreen window (a video) on the island's output hides the rest notch
  (`island.fullscreen.hide`, on by default): not drawn, no input, the top edge opens nothing. Peeks follow
  `peek.fullscreen` on their own (`IslandState.fullscreenWindow`, also with the notch not hidden): `"quiet"`
  lets keys and critical notifications through; the others wait, and on leaving fullscreen those that came
  more than `peek.fullscreenWait` (300 s) ago leave the queue (history only). `"all"` lets every
  notification through but low ones, and status changes, `"none"` nothing. A pairing request peeks under
  `"quiet"` and `"all"` (the class `"critical"`) and waits under `"none"`. States opened on purpose (keybind, a pairing request to type) open
  as usual and end hidden again. A side monitor's notch is unmapped while its output shows a fullscreen window.
  Detection is per output in the compositor layer (`Compositor.fullscreenOn`): Hyprland reports it per
  workspace (`hasFullscreen` of the output's active workspace); niri's IPC doesn't, so each output remembers the
  toplevel that last had the keyboard focus there (wlr-foreign-toplevel) and is fullscreen while that one is.
  The island's own focus (pinned) and focus on another monitor change nothing; another workspace on the output
  takes its focused window anew. niri limits: a floating window focused over the video shows the notch, and
  windowed fullscreen (`toggle-windowed-fullscreen`) hides it over a tile.
- The lock screen is its own session-lock surface per monitor (`shell/lock/`, see "Lock and idle"), not part of
  the island.

## States (from the design draft "Island Shell v2")

1. Rest: thin notch at the top edge (16px), workspace dots only (`workspaces.empty` false: only the ones
   with windows and the active one; an urgent one's dot turns ink and pulses once). Peek: a compact row in
   its place for one event (see "How the island works")
2. Normal bar: workspaces, clock in the centre, tray and battery on the right, the battery at the outer edge
   after a 1 x 14 divider (the default zones, `bar.left/center/right`; `bar.battery`: only a laptop battery,
   also a UPS, or none; before the tray the keyboard layout's short name, `EN`, with more than one layout,
   `bar.layout`: niri's layout names through xkeyboard-config's indicators (a JSON the package builds,
   `services/Xkb.qml`, which the lock screen will reuse), Hyprland's layout codes). The tray
   draws its icons in the accent colour (`bar.tray.tint` accent, owner 2026-12-13; or mono: dim; a MultiEffect beside a hidden icon; not with the software
   renderer, which draws no shaders) and in colour under the pointer or while one asks for attention (an
   accent dot under it). It folds into a `+n` chip before the bar passes 60 % of the output, or past
   `bar.tray.max` icons; `+n` opens the tray list (`TrayView`, the tray module's panel `tray`), a row per folded
   item (click activates, middle secondary-activates, right or its button opens the item's menu). The synth in the free space (on by default, `bar.synth`; it takes no
   clicks): columns of up to four dots rising from the bar's bottom edge, following the output's
   spectrum from cava (stereo: the left channel left of the centre, the right one right of it, the low
   ends next to the centre), under a soft mask that fades them out before every zone and the centre (the
   caption's width while one shows, else the centre zone's); only while audio plays (in 400 ms, out
   over 1200 ms once the levels fall silent) and with full `island.motion`. cava runs only while it may show:
   the bar open, `bar.synth`, full motion, the media module on (the bar's first core read of a module's
   state: `Settings.moduleOn("media")`). No media
   title under the clock (owner: distracting); it is in the media state. Under the bar hangs a compact dock
   with an icon per state in sections with dividers (launcher, clipboard | network, VPN, server | sound, media
   | display, wallpaper | notifications, settings, power: the registry's views (`island views`); `dock.sections`; VPN and
   server only with `vpn.enable` / `server.enable`). Shown on hover; the keybind pins it. The centre is the
   island's only tooltip, the caption slot (design, `bar.caption`; `shell/island/Caption.qml`): 250 ms on a
   dock icon, a workspace dot ("Workspace 3 · 2 windows": `Compositor.windowCount`, niri from its window
   events, Hyprland from Quickshell's toplevels per workspace), the clock, the keyboard layout ("Keyboard
   layout · English (US)"), the battery, a tray item or a media title cut short names it there in place of
   the clock;
   another item swaps at once, the clock returns 400 ms after the last hover, nothing resizes the bar
3. Launcher: search apps, ranked by how well they match, then by frecency; their actions; a calculator (`=`) and
   a command runner (`$`, with Recent). See "Launcher"
4. Network: Wi-Fi (incl. WPA2/WPA3-Enterprise), Bluetooth. Display: a brightness slider per display and
   the keyboard light (see "Brightness"). Sound: volume with mute (up to sound.max, boost above 100 %);
   the output as a chip opening the outputs inline (default sink picker; kind icon, Bluetooth battery from
   Quickshell.Bluetooth by api.bluez5.address) and the apps playing audio with their own volume, a mute
   button beside each app's slider (one row per app: all of a browser's tabs together), two lists that each
   scroll within the panel; a right click on an app opens Play on under it (`pw-metadata <stream id>
   target.object <sink object.serial>`, the node.name only while the serial isn't known, `-d` for the
   default: WirePlumber 0.5 re-links a running stream and remembers it per app, but stores the target
   only for a serial; wpctl can't move a stream, pactl needs pipewire-pulse). The microphone (default
   input) while an app records (`sound.mic`): the capture streams linked from an audio source, from
   `Pipewire.linkGroups` (not PwNodeLinkTracker: in Quickshell 0.3.2 its update gives up at the first
   link to a monitoring stream, media.category Monitor or Manager, keeping a stale list), only through
   an Active link (a filter idling on the mic is not recording) and not a peak meter (stream.monitor,
   media.category Monitor or Manager); a sink's monitor reader (cava) doesn't count. Those links and
   streams are bound always (a link's state needs it); the outputs' and the app streams' properties
   only while the sound view is open (PwObjectTracker). The bar's first `tray` part (the tray module's) shows a mic glyph
   before its icons for as long (Bus's microphone provider, `MicProvider`, in the module's `Main.qml`):
   one icon's room off the tray's fold, its caption the apps, a click opens Sound
5. Notifications: Do not disturb as a row with a switch and buttons that set its time, the history grouped
   by app in cards (newest first), the muted apps in a row at the bottom (see "Notifications")
6. Clipboard: searchable history (cliphist) with pinned entries, pastes into the focused window; password
   manager copies skipped or removed by their clear (see "Clipboard")
7. Wallpaper: a strip picker over the wallpaper folder (see "Wallpaper")
8. Power: the battery's line (level, red when low, UPower's time left or until full) while a battery is
   present; a profile switcher with a glyph per profile (power saver, balanced, performance) when
   power-profiles-daemon runs; the tiles power.actions names, in its order (default all six): Awake
   (Idle.keepAwake, lit while on, the panel stays open), lock, sleep, restart, shut down, log out; restart,
   shut down and log out ask first (`power.confirm`: held 600 ms with a ring, twice within 2 s, or not at
   all); keys: Left/Right between the tiles, Up/Down to the profiles and back, Enter (held or twice), L
   locks, 1 2 3 pick a profile, F1 or `?` the keys
9. Media: one card for now playing (MPRIS): cover art (72 px; a click focuses the player's window and
   closes the island) or a tile with a music note, title (scrolls to its end and back while it doesn't
   fit; with island.motion "reduced" or "off" cut, whole in the caption slot on hover), artist · album,
   elapsed left and total right under the seek bar (click jumps, a drag seeks once on release; the
   pointer shows the time under it; only when the player can seek and reports a length; without a
   length, or for a stream that plays at its length for 3 s, a LIVE tag); a footer with the player's
   name, or chips when there are several (a dot on one playing in the background; past `media.players`
   a `+n` chip opens the rest as a list, each row with what it is on), and previous, play/pause (34 px
   accent disc), next, dimmed where the player can't. Keys: Space plays or pauses, Left and Right seek
   5 s, Shift+Left/Right previous/next, Tab the next player. No volume (its app row in Sound). The
   position is polled only while the view is open and playing. The current player is the one last used
   or last started (a pick, an action from the view or IPC stamps it as used; a start of playback as
   started); before either, the one playing, else the first. A chip or a list row picks it
   (`Media.select`). `media.ignore` hides players by identity, desktop entry or bus name. IPC `media
   toggle|next|previous` acts on the current one, for media keys that should follow the view
10. VPN (optional module): status, server switcher
11. Server (optional module): status from a Prometheus URL, read-only
12. Settings (core, `settings.enable`; `island/views/SettingsView.qml`): every key the page shows (not
   `advanced`) with the value in effect, in groups (`CoreSettings.groups`, then one per module in the
   dock's order); a control per kind (switch, segmented, stepper, text field, a list's summary with Open
   file); changes go to overrides.json (dot and Reset); read-only for a declared config. See README
   "The settings page"

Bigger states (design draft section "2a, bar as header"): the bar stays where it is as a header with the dock
right under it, and the state's panel opens below the dock (so the dock icons never move), slightly narrower
than the bar.

The outline (design shapes E, D and B, `shell/island/IslandShape.qml`): one Shape for the whole island. The
rest notch and peeks hang from the top edge with concave fillets; the bar floats `floatGap` below it, all
corners round, and the fillets shrink away as it leaves the edge. The dock is a lip of the bar with concave
shoulders; with a panel the lip is the panel's width and holds the panel in a sunken frame that rises into a
tab around the open panel's dock icon (that icon has no hover disc, its glyph takes the accent). A line
(`island.separator`) parts bar and dock. One shadow for all of it: a blurred copy of the outline beside it
(with `theme.source` "gnome" also a 1 px dark outline around the shape), never a `layer.effect` (the software renderer, used by the gallery, then draws nothing). The path is a function
of a few animated numbers in `IslandBody` (header size and position, corner radius, lip width and depth, frame
height, tab position and rise); the lip is clamped to the header, so the outline never crosses itself.

## Network

- Part 1 (built): NetworkManager through Quickshell.Networking (`modules/network/Network.qml`). Wired row above the
  tabs when a wired device exists ("Connected · link speed", or "No cable" dimmed); Wi-Fi on/off, a list
  scanned while the panel is open (Quickshell rescans every 10 s while its scanner is on), connect to saved, open and
  WPA/WPA2/WPA3-Personal networks (the key is saved with the new profile; a failed first attempt removes the
  profile it created), disconnect, forget. A saved network whose key changed asks for it again after a failed
  connect. Wi-Fi and Bluetooth are tabs, each only with its device, then the shown radio's switch; the
  list shows `network.rows` rows (3.5: the fourth half shown and faded, a hint that it scrolls), then scrolls, and
  keeps that height with fewer rows, none or the radio off (`network.rowsFixed`), so the buttons under it never
  move; an open card grows the Wi-Fi list to show its row and the card, a focused field scrolls into view, and the
  panel's height limit caps it all. Every row of both lists is two lines high, so two rows make the same panel
  in either tab. The Wi-Fi list keeps its order while the pointer is on it or a row is
  open. A row's second line only when it says something (Saved, Enterprise, progress, a failure in red); under
  the pointer Connect (and Forget for saved ones) as buttons. One row opens at a time, with a card under it: a
  click on the connected row shows its local address, band and channel and speed (`nmcli`, read when the card
  opens; without it none of them), Forget and Disconnect, never the public address. A new Personal network's
  key is asked in a form under its row (joined through Quickshell, so without nmcli too): "At least 8
  characters" in the warning colour while too short, Join once it would do; while connecting the field is
  read-only and Join hides; a refused key says "Wrong password?" on the row and stays in the field, selected.
- Part 2 (built): the system's `nmcli` for what Quickshell can't create: **WPA/WPA2-Enterprise (802.1X)**
  and hidden networks (`Network.join()`). nmcli is not bundled: it must match the running NetworkManager, like
  the systemd tools; without it a new Enterprise network says "Needs nmcli for 802.1X" and the "Other network" form says
  nmcli is missing ("nmcli not found" and Cancel). A new Enterprise network in the list opens a form under its
  row, the "Other network" button one at the list's end: Name (SSID) and security (Open, WPA2/3, 802.1X) for
  "Other network"; for 802.1X PEAP or TTLS, inner authentication (PEAP: MSCHAPv2, GTC; TTLS: PAP, MSCHAPv2,
  MSCHAP, CHAP), username, password, CA certificate (System by default, a CA file, or None with "Server not
  verified"), then an optional domain (`domain-suffix-match`) and anonymous identity, shown with the rest.
  Browse… beside the CA file field opens zenity's file chooser (`modules/network/CaPicker.qml`; the desktop
  portal's chooser where there is one, GDK_DEBUG=portals and GTK_USE_PORTAL=1); the package puts zenity on
  `PATH`, and without it the button isn't there. The focus goes to the island's monitor first (niri opens a
  new window on the focused output), the panel lends the chooser the keyboard (see "How the island works"),
  the file picked goes into the field, which takes the focus (dropped when the field went meanwhile).
  Closing the panel, switching to another one or a Bluetooth pairing request ends the chooser.
  The choices are segmented controls where the design draws dropdowns (there is no dropdown control). Join
  waits until nothing is missing; like a phone's form, nothing NetworkManager accepts is refused. WPA3 Suite-B 192
  (EAP-TLS), dynamic WEP and LEAP stay unsupported. Every form is one item outside the rows: a scan that
  re-sorts the list or drops its network keeps what is typed and the focus (the dropped row stays while it is
  open). A form keeps its values while Wi-Fi is off. Closing the panel (the island closing, or another panel
  shown) closes the open form and forgets what was typed; a join already running keeps its form until it
  ends. A failure shows in red with the password selected, or, with the panel closed, as a low notification
  (`Bus.notify`: the view never names `Notifications`), the form then closed.
- How a join runs: `nmcli connection add` with a preset UUID and autoconnect off (else NetworkManager tries the
  profile without secrets and races the next step), then `nmcli connection up uuid <U> passwd-file /dev/stdin`
  with the secrets written to its stdin, which is closed after them; then autoconnect on. Secrets never go on a
  command line, into a file or a log. NetworkManager saves them into the profile before it checks them, so any
  failure or Cancel deletes the profile (`nmcli connection delete`). Profiles are system-wide like part 1's
  (polkit `settings.modify.system`; NixOS gives the `networkmanager` group all NetworkManager actions); a
  refusal shows as an error. A join killed by a shell exit or reload may leave a saved profile with
  autoconnect off (and the secret it got); Forget removes it.
- No secret agent of its own: a prompt NetworkManager raises later shows up as a failed connect. Only during a
  join is there one, nmcli's, for that one `connection up`. The shell as secret agent can come later.
- Bluetooth through Quickshell.Bluetooth (`modules/network/Bluez.qml`): on/off, devices, connect, pair, cancel a
  pairing, forget, "Pair new device" (discovery for up to 60 s, the adapter visible meanwhile) and "Visible"
  (discoverable for 3 minutes, so a phone can find the machine and pair from its side; a search running then ends it
  with the search). The Bluetooth tab lists the
  paired devices, then under Nearby the devices not paired that BlueZ knows ("Paired" labels the first part only then); a row leads with its
  type's icon (BlueZ's device icon name; an unknown type gets the Bluetooth glyph), a device not paired has its type
  as second line, the connected one is lit with its battery and a green dot; under the pointer Forget (a paired one)
  and Connect, or Disconnect. Devices without a name of their own stay out of the list (BLE adverts would flood it).
- The shell is BlueZ's pairing agent (`plugin/`, setting `bluetooth.agent`, on by default, and only while
  `bluetooth.enable` and the network module are on: `Bluez.agentWanted`; off leaves pairing to the system's own agent). Capability KeyboardDisplay, registered as the default agent, so it also gets
  pairings the other device starts and service requests. Covers numeric comparison (phones), passkey shown for
  typing on a keyboard, passkey and legacy PIN entry, incoming pairing and service authorization. With the
  island closed a request to confirm, authorize or show peeks with its answers (see "Pairing peek"); a code
  to type, or any request while the island is open, opens the network view on its Bluetooth tab with the
  prompt at the top of the list, in the open-row shape (`PairKinds.code()` spaces a code for the peek and the
  prompt alike; a passkey field takes digits only, a legacy PIN 1-16 printable ASCII characters, as BlueZ counts
  bytes; a service request names its profile from `PairKinds.services`, none for an unknown UUID); `myelin ipc call bluetooth accept|reject|submit <code>` answers it too. A device that pairs from its side or asks for a service is trusted once
  accepted, so it reconnects without asking. One agent per process survives a hot reload and registers again
  when bluetoothd restarts. BlueZ doesn't say when a later agent takes over as default; that one then gets the
  pairings the other side starts.

## Notifications

- Built: the notifications module (`shell/modules/notifications/`, `notifications.enable`; off: another daemon
  takes the name). `Notifications.qml` is the server, through Quickshell's NotificationServer (capabilities:
  actions, images, body markup and hyperlinks, persistence). Quickshell only receives; timeouts, queue, history,
  Do not disturb and mutes are the shell's. `keepOnReload` is off: the history file covers a reload, and carrying
  the old generation's objects over would add each one twice. mako has to be removed including its D-Bus
  activation file, else it takes the name whenever myelin is down. The NotificationServer sits in a
  `LazyLoader` active while the module is on (the singleton outlives a module turned off at run time);
  Quickshell's server is one per process and never lets the name go, so turned off at run time the name
  stays myelin's until a restart (notifications sent meanwhile are dropped). The NixOS module's D-Bus
  activation file follows `notifications.enable` in its settings. `Main.qml` holds the source, the
  `notifications` IPC target, the launch-failure hook and Bus's `NotifySink`; the `peek.*` keys stay the
  core's (the peek engine's), those only notifications read do nothing without the module.
- Each notification is a `NotificationEntry` (QtObject) with its own id (`<arrival ms>-<counter>`; the D-Bus id
  restarts at 1 each run). While the app's notification lives, the entry links to it and copies its in-place
  updates (replaces_id); the link turns null before the object goes away (a `closed()` handler never calls
  dismiss() or expire(): the id is still mapped then).
- Peeks queue (`notifications.popups`: queue or replace). `NotificationSource`, at its turn from `Peeks.pick()`, takes the best waiting entry
  (see "Which peek, when") whenever it may show and peeks it with the entry's own time (`notifications.timeout.*`, the app's timeout when
  `respectAppTimeout`; critical ones none, until clicked; one pushed aside its
  remaining time). `IslandState.peekEnded`
  (one place, with a reason: timeout, clicked, dismissed, replaced, opened) tells `Notifications.peekDone`; a
  notification pushed away by another peek or an opened state goes back to the front of the queue when it
  may still peek, unless the notifications view opened (all seen, queue emptied). The queue isn't saved:
  after a restart the waiting ones are only in the history. A click ends the peek as "clicked" (the action ran or
  `IslandState.openPeekTarget` opened its state directly, not through `open()`, whose "opened" would requeue
  it): seen, done. Which state a click opens comes from `Notifications.clickTarget` (rules matched on app name
  and summary); the service returns a name only, IslandState checks it and falls back to the history. Peek timeout under `history.keep: "dismissed"` does not
  expire the D-Bus object, so replaces_id and actions keep working while it is in the history.
- Do not disturb is the view's first row (owner, 2026-12-16; the design's moon is gone): its state as the
  subtitle (`History.dndText`), a switch on until turned off, or for `notifications.dnd.duration` minutes;
  IPC `dnd` toggles the same way (`Notifications.toggleDnd`). Under it a button per `notifications.dnd.steps`
  (minutes, `History.stepLabel`: "+1h") adds its time to the end, from now while off or on until turned off
  (`Notifications.addDnd`); `notifications.dnd.morning` set adds "Until HH:MM"; ∞ keeps it on until turned
  off (primary while it is). A minus first ("−1h", the first step; owner 2026-12-16) takes that time off the
  end (`Notifications.subtractDnd`; an end at or before now turns it off); it acts only while it is on with an
  end and stays in place disabled otherwise, so the other buttons never move.
  The dock's bell shows a moon while it is on (`dockLive.path`, from the view).
- Rules: Do not disturb (critical ones pass, timed ones end on the clock's minute tick, not a long timer that
  stops in suspend), per-app mute (state, not a setting), stack tags replace, repeats within a window are
  dropped, updates re-peek per `repeekOnUpdate`, progress from the `value` hint, transient ones stay out of
  the history.
- The view (design v2.1, owner changes 2026-12-16): `History.js` (pure, shared with the service and the
  gallery's fixture) orders entries newest first (`notifications.history.criticalFirst`: critical ones
  first), groups them by app key (a group by its first entry the same way) and picks a muted app's name and
  icon (its newest entry, else its desktop entry, else the key). Each group is a card (a faint fill, the
  header inside at the top, its entries under it; owner: groups have to read as groups); not grouped, no
  cards. A group header shows the app's icon, name and ` · n` with a chevron only for more than one entry,
  under the pointer the icon buttons Mute (bell-off) and Clear (×) before the chevron;
  an entry its picture or an empty box of the same size (the app's icon is on the header), the summary on
  one line, two body lines with ` · n%` and a bar for progress, its age (× in its place under the pointer);
  a critical entry only a red summary (owner: an edge read like a hovered row). Rows are smaller than the
  design's (body lines 1.3 times the font size; owner: rows felt too big). A header is an icon button high
  with the card's padding above, below and at its right (`Theme.groupHeaderHeight`; owner 2026-12-16: the
  buttons touched the card's edge, wants even padding); the muted apps' row keeps 24 px. The muted apps are
  one closed row at the bottom, shown whenever an app is muted (also with an empty history), closed each
  time the view opens. An update keeps a progress notification's time and place.
- The view's selection: `selectedId` (the entry's own id, so arrivals don't move it) with its index in
  `shownEntries` (`History.visible`), kept in step by one handler on that list (gone: the entry now at its
  place; hidden by a group the user closed: the group's first; hidden by an arrival in its closed group: the
  group opens). Only an explicit selection (a key, a click, a peek click) scrolls the list to it
  (`revealPending`); rows rebuilt by a list change never do. Only the selected entry shows its actions and
  four body lines. Its selection fill shows only after a key or a click on an entry (`fillShown`; owner
  2026-12-16: the fill on an entry the pointer never touched read as a stray highlight): on opening and
  after a peek click the entry is selected without it, and the first Up or Down only shows it. Keys go to the view (it takes the focus
  while active, like the wallpaper picker); a click selects, a second acts (`notifications.history.click`). A peek click that lands on the notifications view (its own
  target or the fallback) sets `Notifications.focusId` after `openPeekTarget`; the view selects that entry
  (opening its group) on opening or when it changes while open, and clears it.
- `NotificationStore.qml`: the history file (written on the next event-loop turn, read on start, `history.persist`), the state
  file (DND, mutes; kept regardless), the image cache. Folders 0700, files 600, made before FileView first
  touches them. Images are saved at arrival as 96 px PNGs: an Image in a 1x1 transparent layer surface, mapped
  only while images wait, and grabToImage (image-data URLs die with the notification, so it has to happen while
  it lives).

## Launcher

- Built: `modules/launcher/Apps.qml` over Quickshell's DesktopEntries (Type=Application, not Hidden/NoDisplay,
  rescanned live). A search index (lowercase, accents dropped) is built once per scan, not per keystroke;
  items stay the same objects, so the list (a ListView over a ScriptModel compared by identity) keeps its
  rows while typing. Matching lives in `services/Match.js`: tiers, best first: the name is the query, it starts
  with the query, a word of the name starts with it, its letters in order (fuzzy), generic name, keywords (match,
  never shown), desktop id / comment (3+ letters) / a category's start (3+ letters), the Exec basename
  (`entry.command`, past `VAR=value`, `env` with its options and `flatpak run` with its options), a typo of
  the start of a name word (one edit, two from 8 letters) last. Ties: frecency, then the typed share of the
  name (shorter name first), then the name. Empty query: frecency, then name; at most 50 rows.
  OnlyShowIn is not applied (Quickshell 0.3.2 doesn't expose it).
- Lit letters: texts are folded one character at a time (NFD, marks dropped, lowercase) and each folded
  character keeps the [from, to) of the original it came from, so a match maps back even where folding
  changes the length (decomposed accents, Hangul). `Apps.ranges(keys, query)` gives { name, generic }
  ranges in the original texts: the name's run (start, word start, inside) or each fuzzy letter, else the
  generic name's run. Computed per row from (item.keys, query), never stored on the items.
- Frecency (`modules/launcher/AppUsage.qml`): per app { score, at, lastUsed, name }; value(now) = score x
  2^(-(now - at) / H), H = `launcher.frecency` days (14, at least 1); a launch sets score = value(now) + 1,
  at = now (even when the stored `at` lies ahead). A version 1 file ({ count, lastUsed }) is read as score =
  count at lastUsed and written as version 2; times ahead of now are read as now. `launcher-usage.json` in the state folder, 0700/600 like the
  notification files. Never written before it was read (a launch before that is merged afterwards); an
  empty file is a fresh start; broken JSON or another format is never overwritten. Pruning only on save
  and only for ids missing from a non-empty app list that weren't launched for 90 days. Actions count for
  their app; typed commands don't count.
- Launching (`services/Launch.qml`, core: also for links in notifications via `xdg-open`): `systemd-run --user
  --scope --slice=app.slice --unit=app-myelin-<escaped id>-<random>.scope` (systemd's desktop environment
  naming; no `--unit` past 255 characters), so a launched app is not in myelin.service's cgroup and lives
  through a shell restart. No systemd-run on PATH (warned once): a plain detached child; without the
  launcher module every launch gets its scope too. Quickshell's `execDetached` has no XDG
  activation token in 0.3.2, so a compositor may not focus the new window on its own. Terminal apps run in
  `launcher.terminal` (a command line, default `xdg-terminal-exec`, which the NixOS module installs;
  `Apps.splitCommand` makes its words: spaces separate, quotes group, a backslash escapes, no shell; Apps
  hands them to Launch with each launch); actions follow their app's Terminal key.
- Environment: the launcher (`myelin`) and a wrapped Quickshell (nixpkgs') prefix (not set) Qt plugin and QML
  paths, `XDG_DATA_DIRS` and `PATH`; unsetting them would also wipe the session's own values (qt6ct, icon
  themes). The launcher also sets `FONTCONFIG_FILE` (the shell's own fonts, see "Fonts"). So the launcher first
  saves them as `MYELIN_ORIG_<name>` (only where set, so unset and
  empty stay apart; `MYELIN_ORIG=1` marks the snapshot), and a launch restores each (unset where it was
  unset) and drops the `MYELIN_ORIG*` variables and `QS_CONFIG_PATH`. A run from source has no snapshot
  and leaves them as they are.
- Calculator (`modules/launcher/Calculator.qml`, `Calc.js`): a recursive-descent parser, no eval; `^` right-
  associative and above a sign, `%` remainder, division by zero an error row. What it can't parse goes to
  `qalc -t -- <text>` (`launcher.qalc`, only in the calculator mode, not in "auto"): 150 ms debounce, one
  process, stopped on new input and after 2 s; `waiting` (the row's "…") is true while that process runs,
  so the ellipsis never flickers while typing, and `viaQalc` marks its answers ("via qalc"). qalc's command(), export(), load() and plot() run commands or
  touch files, also as `2export(` or via `\u` escapes, so text containing those names, a quote or a
  backslash never goes to it. The result is copied through `Calculator.copy` (Quickshell.clipboardText)
  while the island still has the keyboard; the row flashes (`ItemRow.flash()`, `Theme.flashDuration`) and
  its `flashed` signal closes the island.
- Look: the field and rows only (no counter, no hints). App rows are `ItemRow`s one line high
  (`Theme.rowIconSize` lead, `rowInset` above and below): the icon, the name, the generic name as the
  row's `detail` (muted, right; it shrinks first, to `Theme.rowDetailShare` of the row, then the name
  elides), the lit letters as `titleMatches`/`detailMatches` (ItemRow builds the StyledText with `&`, `<`
  and `>` escaped; views never build colour markup), the `›` in the row's `actions`. The list shows
  `launcher.rows` rows at most, never past `panelMaxHeight`, then scrolls under a `ScrollFade`. A row's
  actions are folded to no width while hidden rather than made invisible: a hidden layout doesn't follow
  its items, so an action that became visible meanwhile never counted (the calculator's copy button).
- Pointer: `patterns/HoverSelect` selects the row the pointer moves onto. Qt also reports hover when the
  scene changes under a still pointer (a list re-sorting while typing); HoverSelect compares the pointer's
  scene position with the last one and ignores those, and the first position after the pointer came in
  only counts as the start.
- Keys: the search field takes them all in one handler before TextInput (Enter with and without Shift,
  Tab and Backtab so the focus stays); Right opens actions only at the end of the text with nothing
  selected; in an app's actions Left at the start of the text and Backspace on an empty filter go back
  (Field `backOnLeft`, `backOnEmpty`), else they edit. Up/Down wrap round, Ctrl+J/K and Ctrl+N/P
  stop at the ends (Field's `moved` says which key it was); Ctrl+K moving replaces TextInput's
  delete-to-end in every list field. Ctrl+Tab goes on to the island.
- Esc (owner 2026-12-12, the design's): empties the field, closes on an empty one; in an app's actions
  it goes back first, with the key help showing it closes the help first. `launcher.escape: "close"`
  is the earlier close-at-once. The island's own rule (a click pressed before a close is dropped)
  is untouched: the launcher's Esc closes through `IslandState.close()` like any other.
- Key help: F1 anywhere, `?` only on the empty app search (elsewhere it is text), shows KeyHelp in
  place of the rows; any key closes it (one that types goes on into the field). KeyHelp holds the
  rule (`open`, `keys(event, questionOpens)`); the view says where `?` opens it. The rows come from
  the view's one `keyList` (a line per key with what it does in each mode, following
  `launcher.shiftEnter`, `launcher.escape`, `launcher.tab` and the modes turned on).
- Shift+Enter (owner 2026-12-12, the design's): on an app or an action it opens it on a new empty
  workspace. The order is close() (its restoreFocus sends the focus back to the monitor the island
  was opened from) -> `Compositor.focusEmptyWorkspace()` -> launch: niri fixes a new window's output
  and workspace at its first configure, so the focus has to be there before the app starts. niri:
  the unnamed empty workspace with the highest index on `Compositor.restoreTarget` (else the
  focused output), FocusWorkspace by id; none: the app opens where the focus is. Hyprland:
  `focusmonitor` + `workspace emptym` (untested). `launcher.shiftEnter: "run"` keeps the earlier
  Shift+Enter (the typed text as a command). In the calculator Shift+Enter copies and keeps the
  panel (the row flashes); in the command mode it runs the command in `launcher.terminal`
  (`Launch.run(["sh", "-c", cmd], { terminal: Apps.terminal() })`, no `$TERMINAL`).
- Recent: the command mode's empty field lists the commands run before (`AppUsage.commands`), typed
  text shows the one command row. `launcher-history.json` (version 1, newest first, no duplicates,
  at most `launcher.history`) is made 0700/600 with the usage file (one `Paths.prepare` call),
  read before any write, never overwritten when it isn't such a file; `launcher.history: 0` keeps
  none and empties the file, a lower value shortens it at once. A command with a leading space is
  run but leaves no trace of its text (a shell's ignorespace, carried further): not in Recent,
  `Launch.run`'s `keep: false` keeps its command line out of the log, its name (the scope's
  description, in the journal; the failure notification) is "Command", and that notification is
  transient (peeks, not in the history or its file).
- Failure watch: `Launch.run(..., { watch })` (the launcher's apps, actions and commands; not
  `xdg-open` from notifications) starts a short-lived `sh` watcher outside the scope instead of
  `execDetached`: it runs the systemd-run command line in the background (`env
  --default-signal=INT,QUIT`, as a background job of `sh -c` ignores them), checks it with `kill -0`
  every 100 ms for 2 s (`env` and `sleep` are coreutils' from the launcher's PATH, resolved once at
  start and passed in by path: the launched program's PATH could hold an `env` without the flag), takes its status with `wait` if it ended, else exits 0. systemd-run --scope
  execs the program, so the status is the program's. A status other than 0 emits `Launch.failed`;
  the notifications module's `Main.qml` turns it into `Notifications.post` (a low entry made like restored ones, no D-Bus round
  trip; no Launch <-> Notifications cycle): "Blender · couldn't start", "htop -d 5 · exited 1". A
  command's output goes to the journal through `systemd-cat -t myelin-run` when that is on PATH and
  it doesn't run in a terminal.
- Actions: the app's name is a back chip in the field (Field `chip`, the `Pill` widget with an icon); the
  text filters the actions (`Apps.actionsMatching`); the results' query and selected app are kept and put
  back on the way out.
- Modes (owner 2026-12-11): the field has a mode of its own (apps, calculator, command), shown by its
  glyph and placeholder. Typing or pasting `=` or `$` first in the app search switches to that mode on the
  text change and drops the character, on the next turn of the event loop (text set from inside the change
  handler never reaches the view's `query` binding); the mode is set before the text, so the change this
  makes finds the field out of the app search and doesn't switch again. Backspace on the empty field goes back to
  apps. Tab cycles apps, calculator, command (Shift+Tab backwards) keeping the text; modes turned off are
  skipped (their character is then plain text); with only apps Tab does nothing. The launcher's
  `keyFilter` takes Tab first; in an app's actions it leaves Tab to the field (moves). `launcher.tab:
  "next"` keeps the earlier Tab = move. The calculation or the command is one row over the list (also the
  "auto" calculation, with the matching apps under an "Apps" section).

## Clipboard

- Built: `modules/clipboard/Clipboard.qml` with `clipboard.sh` beside it. One watcher, `wl-paste --watch sh
  clipboard.sh watch …`, restarted 1 s after it ends (backing off to a minute while it keeps failing; one
  warning; not found: one warning, no retries). wl-paste runs the script once per selection change and
  waits for it, so events are serial. The script asks `wl-paste --list-types`: a `text/plain*` type
  offered stores stdin (wl-paste gave text/plain;charset=utf-8 first); else the first of image/png, jpeg,
  gif, bmp, tiff is fetched with `wl-paste --type` (stdin, some other type, is discarded); else a
  `text/uri-list` (a file manager's copy) is fetched and stored as text; else nothing (other `image/*`,
  e.g. webp, avif, svg: cliphist's preview can't read them). `sensitive` and `nil` data is read to
  /dev/null, never written to a file. After an image, the oldest images go beyond `clipboard.maxImages`
  or beyond 256 MiB together (the sizes cliphist's list shows; the session history is in RAM).
- 5 MB cap (5000000 bytes, cliphist's own: its store drops anything longer): stdin and a fetched type are
  read through `head -c` 5000000 + 1 bytes, so a bigger offer never lands in memory or a file whole,
  and the read stops there (closing the pipe early gives the
  source EPIPE, as any paste that stops reading does); every read is cut off after 10 s (`timeout`), so
  a source that stalls can't hold up the watcher (wl-paste waits for the script). A copy cut off
  before it ended is not stored (logged `timeout`). A bigger image is stored as the text
  `\001myelin:too-large <type>` instead (Clip.js: kind `large`, "Image too large"; anything after the
  type, the byte count earlier placeholders carry, is ignored; `Clipboard.pick` copies nothing for it);
  bigger text is skipped, logged `too-large`. The package uses stock cliphist; the script's cap equals
  cliphist's limit, so nothing the script passes on is dropped by cliphist.
- Clear rule: a `data` event whose text is 0 bytes or one NUL (Chromium's Bitwarden writes "\u0000")
  deletes the newest history entry only if that is the id the last event stored. The script reads the
  newest id before and after each store and records it in `$XDG_RUNTIME_DIR/myelin/clipboard-last` only
  if it changed; `sensitive` (x-kde-passwordManagerHint offered, whatever its value), a copy not stored
  (over the cap, whitespace only), NUL-only text, images off and unknown types record "skipped", and so
  does a clear. `nil` (selection
  gone) never deletes and leaves the record alone: Zen clears Bitwarden's copy as `nil` followed by 0-byte
  text (seen on hardware 2026-12-11), so the clear must still match the stored id after a `nil`. Whitespace-only text is no clear (copying a blank line deletes nothing).
- Every cliphist call goes through the script: `umask 077`, `-config-path=` (empty: no config file),
  explicit `-db-path`, `-min-store-length 0`, the `CLIPHIST_*` variables unset; a store into the history
  passes `-max-items` and `-max-dedupe-search` both `clipboard.max`, so copying anything the history has moves it to the top. Ids and
  paths are positional arguments, never part of a command string. Pins: decode from the history db, store
  into the pinned db (`-max-items` and `-max-dedupe-search` 10^9). Unpin: when no history entry has the
  same preview and checksum (`cksum`), the bytes are stored into the history first (on top), then the
  pin is deleted. Both check that cliphist took the bytes (its newest id changed; it drops what is over its
  limit or only whitespace without a word): else they fail, `pin` prints no id (the selection stays) and
  `unpin` keeps the pin; an unpin over the cap (an entry kept by an earlier build) fails before the store.
- Copy: decode into a temp file in `$XDG_RUNTIME_DIR/myelin` (umask 077, removed by a trap), fail on an
  empty or missing entry (an empty clipboard would look like a clear), then `wl-copy --type
  text/plain;charset=utf-8` or `image/<fmt>`. On failure the panel refreshes and nothing is pasted.
- Paste: the island closes first; after the copy, the service waits (at most 1 s) for the island's window
  to lose the keyboard (`Window.active` of the view, bound into `Clipboard.islandFocused`) and for a focus
  restore to end (`Compositor.restoreTarget` empty, see "Keyboard"), then `clipboard.pasteDelay`, then
  `wtype` (zwp_virtual_keyboard_v1): `-M shift -k Insert -m shift` by default. Before the keys,
  `Compositor.hasWindow(focusedOutput)` decides whether a window is there: niri's `Niri.lastFocused[output]`
  (the toplevel last focused on that output; the island taking the keyboard leaves it alone, a switch to an
  empty workspace sets null) still open and on that output; an output with no entry yet counts as having a
  window; Hyprland and no compositor always paste. No window: nothing more, logged `no window, copied
  only`. For Shift+Insert, `clipboard.sh primary <mime>` copies what the clipboard holds now (the pick, read
  like a fetch: `wl-paste --type` within 10 s, at most the cap) into `wl-copy --primary`. Not decoded by id:
  the watcher stores the pick's own copy again and cliphist's dedupe deletes the old id before the keys go.
  On any failure (nothing read, exit 1; wl-copy --primary failed, exit 3) the keys are the `"auto"` ones
  (`Clipboard.autoKeys`), warned once per run.
  `ToplevelManager.activeToplevel` gives the app id for the `"auto"` terminal check only.
- Lists: `cliphist list -preview-width 400` for both dbs on open and 150 ms after a stored or cleared event
  while open; entries keep their objects while id and preview are unchanged (ListView over a ScriptModel by
  identity). Only "please store something first" means empty; another failure keeps the entries and
  retries once after 300 ms. A history text entry with the same (uncut) preview as a pinned one is hidden.
- Entries (`modules/clipboard/Clip.js`, shared with the gallery fixture): parse, search and lit ranges. Each entry
  has a `kind` from its preview: `image`, `large` (the placeholder), `link` (one http, https or file URL,
  or a mailto: address), `colour` (#rgb, #rrggbb, #rrggbbaa, rgb()/rgba(), oklch() through
  `theme/Oklab.js`; `swatch` as Qt's #aarrggbb) or `text`; a preview cut short ("…") is text. A text or
  link that is one `/…` or `~/…` path, or only file:// URLs (a uri-list), carries `path` (the first) and
  `more`; `Clip.kindOf(entry, Clipboard.files)` makes it `file` when the path exists, so one file:// URL
  is a file when it exists, else a link. Search folds like the launcher
  (`Match.fold`: any case, no accents), every word must be in the text; `Match.wordRanges` lights each
  word's first occurrence.
- View (`modules/clipboard/ClipboardView.qml`): the search field (its `note` "Not recording" while
  `clipboard.watch` is off and entries are kept, a trash IconButton with `confirm` as its `trailing` item, gone while the history
  is empty) over one list; no footer, no count, no pinned marker. Rows are ItemRows with `leadSlot`
  (the kind: link and file glyphs, a Swatch, a Picture thumbnail or the image glyph until it is decoded,
  the image-off glyph for `large`; text leaves the slot empty), `actionsOnSelect: false` (Pin or Unpin and
  × only under the pointer, no HoverSelect: the pointer never selects) and `expanded` on the selected row
  (not a placeholder): the title wraps to three lines, an image shows a Picture `previewHeight` high as
  `media` with its text as the caption. The `large` row is muted, nothing on its right. Section
  labels drop while a query is typed; titles and captions light `Clipboard.ranges`.
- Keys: the search field takes them (Field `listKeys`). Up/Down wrap round (`ListPanel.move`,
  shared with the launcher), Tab/Shift+Tab, Ctrl+J/K and Ctrl+N/P stop at the ends, PageUp/PageDown move by a page.
  Enter and Shift+Enter follow `clipboard.onPick`; the view skips a `large` entry (nothing closes, and
  the service copies nothing for it anyway). Alt+P pins or unpins. Delete with the cursor at the end of
  the text and nothing selected in it is Field's `deleteItem`: the entry goes; elsewhere Delete edits
  the text. Esc follows `launcher.escape` (one setting for both search panels; the rule and its key
  help text are ListPanel's `clearOrClose` and `escText`): empties the field, on an empty one closes.
  F1, or `?` on the empty field, shows KeyHelp from the view's one `keyList` (following
  `clipboard.onPick` and `launcher.escape`); any key closes it, and only a printable character
  without Ctrl or Alt goes on into the field (Delete, Alt+P and the arrows never reach the hidden
  rows).
- Selection: the first row on open; after a refresh the selected entry by its key; when it is gone (a
  Delete), the same place, clamped, which is the next entry. A pin is followed explicitly: `clipboard.sh
  pin` prints the pinned copy's id, `Clipboard.pin(entry, done)` hands `done` its key `pinned-<id>`
  before the lists are read again, and the view selects that key once the pinned list has it (no match
  by preview: a cut-short text's history copy stays listed beside it). A changed query goes to the top.
  The selected row grows when it opens, so the list brings it into view (`ListPanel.reveal`, with the
  rows ahead after a move key) on the next turn of the event loop after each change.
- File paths: after each list, `timeout 2 sh clipboard.sh exists <paths>` (`~` expanded by the service)
  in a process of its own, not the one-at-a-time job queue, so a hung network mount delays nothing; the
  paths printed before a timeout still count. The result is `Clipboard.files` ({ key: true }).
- Thumbnails: decoded per image row while the panel is open, one at a time, to
  `$XDG_RUNTIME_DIR/myelin/clipboard-images/<db>-<id>.<fmt>` (600); emptied at start and whenever the
  panel closes (they take RAM; the rows that asked are decoded again on the next open), files of entries
  gone are removed after each list. Images load asynchronously at twice the shown height.

## Wallpaper

- A module (`shell/modules/wallpaper/`, on with `wallpaper.enable`): its `Main.qml` holds the windows, the
  Bus provider and the `wallpaper` IPC target, so with the module off nothing is drawn and the lock's
  wallpaper background shows the ground colour. `Wallpapers` is created only while the module is on
  and outlives a turn-off at run time; then it rotates nothing and makes no login pick (both ask the
  module).
- Built: `Wallpapers.qml` lists `wallpaper.folder` with a FolderListModel (not recursive, watched;
  only the formats the package's Qt image plugins read: jpg, png, webp, bmp, gif, tiff, avif, jxl,
  heic/heif, svg, any case). Whether the folder exists is a `test -d` at start and on a change of the
  setting: FolderListModel lists the shell's own folder for a missing one at start and stays empty and
  never ready for one set later.
- The picks are in `wallpaper.json` in the state folder (`{ path, outputs }`, 0700/600 like the other
  files; never written before it was read; broken JSON is never overwritten). A pick from the picker, IPC
  or rotation is decoded small first (a hidden Image) and saved only when it loads; IPC `set` checks the
  path (absolute, a listed format) at once and answers. Rotation, the login pick and the IPC actions
  wait until the file was read and the folder listed.
- `WallpaperWindow.qml` (one per monitor, from the module's `Main.qml`; a window of its own, not part of the
  island): background layer, namespace `myelin-wallpaper`, all edges, no exclusive zone, no keyboard,
  empty input mask, `wallpaper.color` behind. Two Images: the new one loads hidden and crossfades in
  (`wallpaper.transition`; none for the first image), then the old one's source is emptied, so a monitor
  holds one full-size image. `wallpaper.fill` cover/contain decode at the window's size in device pixels,
  center at the image's own. A failed load keeps what is shown; with nothing shown yet it tries
  `wallpaper.default`, then leaves the colour; one warning per path.
- Picker (`WallpaperView.qml`): keys through the view, focused in the island's focus scope; no
  `wantsKeyboard` (the pinned island has the keyboard, and it would stop the auto-close). The strip's
  frames are placed from a fractional position that slides to the selection (contentMove, morphEasing),
  sized from the screen's aspect ratio; a frame loads its thumbnail only within 3 of the selection (one
  decode size for all, so moving finds them in Qt's cache). The screen control (`Segmented`, with
  `wallpaper.perScreen` and more than one monitor, from `Wallpapers.screens`) never takes the focus: Tab
  is the view's; it starts on "All screens" (`wallpaper.openOn`). A tall screen's frames are the landscape
  ones turned (`frameScale` at most the aspect ratio), smaller still where they don't fit the panel's
  maximum height. Without `wallpaper.confirm` a move records `pending` ({ path, target }) and sets it
  after 150 ms (`setAll` on "All screens"); going to another screen and the view going inactive (any
  close, another state) set a waiting one first, and nothing is set without a move (Enter right after
  opening on "All screens" must not drop every monitor's own pick); no preview. With it, `wallpaper.preview` shows the selection on the desktop after
  150 ms; the view going inactive ends the preview; after Enter the preview stays until the pick is
  checked, so the desktop doesn't flash back.
- `wallpaper.perScreen`: picks per output name; the service takes output names as arguments (`Main.qml`
  passes the island's), it never reads IslandState. Rotation with it gives every connected output its own
  random image and changes the shared one too. A pick for every output (`setAll`) sets the shared one and
  drops the outputs' own picks. `"login"` rotation: a marker with the boot id in
  `$XDG_RUNTIME_DIR/myelin/`, so a restart or (with lingering) a new login in the same boot keeps the image.
- niri's overview backdrop: myelin can't set it; README gives the layer rule plus the transparent workspace
  background it needs.

## Brightness

- Built: `modules/display/Brightness.qml` (the display module) and its panel `DisplayView` (design: its
  own panel, a monitor in the dock's look section before the wallpaper, PanelSpec order 5, `docked`
  false while nothing can be adjusted; the display on the island's output first, "<name> · this
  screen" under it only with more than one display, the others under "Other displays" as
  "<label> · <output>" in the order of the outputs, the keyboard light as steps (Off/On, Off/Low/High,
  Off/Low/Medium/High, from four levels Off/1…n) with at most 4 levels above off, else a slider, the first row without its label when it is alone; the
  backlight's label is "Built-in"; the brightness and keyboard peeks open it). Displays: one backlight from `/sys/class/backlight` (type firmware
  before platform before raw, max 0 and the ddcci driver's `ddcci*` skipped; its output is the first
  monitor named eDP*, LVDS* or DSI*) and every monitor `ddcutil detect --terse` lists as "Display N"
  (invalid, busy, phantom blocks skipped; output from the DRM connector minus `cardN-`). The keyboard
  light: the first `/sys/class/leds/*::kbd_backlight`. The sysfs list is one inline `sh` run.
- Writes: backlight and keyboard light through logind `Session.SetBrightness` on
  `/org/freedesktop/login1/session/auto` (busctl, the system's: no udev rule or group, works only while
  the session is in the foreground; that refusal is quiet, other errors warn once); DDC with
  `ddcutil --bus N --noverify setvcp 10` (ddcutil with the package; the module sets
  `hardware.i2c.enable` with `mkDefault`). One write per device at a time, only the newest value waits;
  the value asked for (`wanted`) shows at once and is where the next key step starts. Reads are dropped
  while a write runs or waits and when a change came after they started (a generation counter); a
  failed write drops `wanted` and reads again.
- DDC jobs (getvcp, setvcp) run one at a time per bus, buses in parallel; `detect` waits for every bus
  to be idle and holds new jobs until it ends. A failed read keeps the display and its value, quietly
  (a monitor in standby doesn't answer); a failed write warns once per bus. Reads: at start, after a
  detect, when the display view opens, after a failed write; never polled (slow bus).
- Reading sysfs: the file (`actual_brightness`, a LED's `brightness`) is watched (inotify; the kernel
  notifies `actual_brightness` on writes and hotkeys) and read every second; FileView
  with `preload: false` and `blockAllReads`, so `reload()` + `text()` reads right then.
- Curve: brightnessctl's formulas (`val_to_percent`, `percent_to_val`, relative steps through percent
  space, a step that changes nothing moves one raw unit, then the clamp to `[lowest, max]`); compared
  against its compiled C in the tests. Two deliberate differences: a negative percent stops at 0
  (brightnessctl raises it to an even power, so "down" near 0 can go up), and doubles instead of
  floats (±1 raw on maxima above ~10000). Only the backlight uses the curve.
- Lowest (design: `display.min`, percent): the backlight's lowest raw value is `display.min` through
  the curve and at least 1, so the panel never goes black (at 1 % the exponential curve lands on raw 1,
  which reads about 6 to 9 % on a panel whose max is 20000 to 100000, 25 % at a max of 255).
- Rescans: 2 s after `Quickshell.screens` changes, once more 10 s later while a monitor has no
  display, and when `display.ddc` changes. IPC `brightness` lives in the module's `Main.qml`,
  which turns what the service returns into the peek; the service never imports the island.

## Lock and idle

- Built (owner's picks 2026-12-11, the other ways are settings): swaylock's look (the theme's solid ground,
  the ring in the theme's colours), clock and date and the ring only on the island's monitor, password only (no
  fingerprint), idle as swayidle did (lock 15 min, monitors off 20 min, lock before sleep, no suspend; dim and
  suspend exist, off).
- Design v2.1 (owner, 2026-12-17): `lock.input` `"field"` (the default) is GDM's layout: at rest the clock and
  date; any key (already typed) or a click brings up the prompt (the clock shrinks and moves up, the user's
  picture from AccountsService or `~/.face` over their initial, the name from GECOS, the field: bullets, a
  Caps Lock glyph and the layout's short name, Tab switches layouts), back to rest after 30 s without input
  unless PAM checks; `lock.clock` false goes straight to the prompt. `"ring"` keeps swaylock's ring, a lock
  glyph in it, the line and the layout under it. Caps Lock is exact (`Myelin.Keyboard`). The sizes are font
  units times `island.scale`.
- Leave (design v2.1): PAM's success sets state `success` and the unlock waits `Lock.leaveDelay` (LockScreen
  binds it to `lockLeaveFill`, 150 ms: the field fills accent); it only postpones the unlock PAM granted,
  takes no input, and a `lock()`, the lock lost or the system going to sleep meanwhile cancels it (back to
  the prompt, locked; a sleep would otherwise run the delay and wake up unlocked). At the success a
  `LeaveCurtain` per monitor (an overlay layer surface under the lock, no input) shows a still copy of the
  face; after the unlock it fades out (`lockLeaveFade`, 200 ms) and goes. Unverified on hardware that the
  compositor shows it with no desktop frame between (locktest); the fallback is fill, unlock, no fade. The
  island closes to rest when the lock comes up.
- `services/Lock.qml` keeps the wish (`wanted`) apart from the real lock: `lock/LockScreen.qml` binds the
  WlSessionLock to the wish and reports `active` (the shell holds the lock) and `secure` (the compositor
  confirmed it) back. Quickshell 0.3.2 signals the end of a lock only through secureStateChanged, while the
  lock object still exists, so that report is read a moment later; an acquire failure sends nothing, so the
  report also runs right after every change of the wish. When the real lock ends while wanted (compositor
  `finished`, another locker, a surface that failed), the wish follows and one retry runs after a second.
  Unlock only on PAM success or logind's Unlock (`lock.logindUnlock`), and only once secure (smithay kills a
  client that unlocks before; a success before that waits). Nothing unlocks on an error. No IPC unlock.
- Hot reload: the new WlSessionLock keeps the old lock only if its own `locked` is true when it reloads, and
  children reload in order, matched by position. So the wish is a PersistentProperties declared before the
  WlSessionLock, and LockScreen is shell.qml's first child (singletons reload after the root tree: too late).
  A second PersistentProperties after it reports the adopted lock. Crash or restart: logind's LockedHint
  (set when secure, cleared on unlock; niri sets it too) makes the next start lock at once; niri replaces the
  dead lock (its red screen) with the new one.
- Keys: a hidden TextInput per surface (NoEcho, sensitive input-method hints) so dead keys and compose work;
  every surface feeds the one buffer. Enter answers PAM's first hidden prompt with it (respond() leaves
  responseRequired set, so the answer is tracked); a further prompt is answered by the next Enter; info and
  error texts show under the ring. Escape clears, and gives up a running check (a hung module can't trap the
  user). The password is never logged.
- PAM: service `myelin` (the NixOS module's, `fprintAuth` mkDefault false), else the package's `pam/myelin`
  (pam_unix from Quickshell's own linux-pam, which runs `/run/wrappers/bin/unix_chkpwd`); a missing file is
  skipped with a warning, so PAM never falls to `other`.
- Before sleep: a logind delay lock is held from the start; PrepareForSleep(true) locks and releases it once
  secure (logind's 5 s max as the backstop); PrepareForSleep(false) takes it again. Release drops every copy
  of the descriptor (the reply message too).
- `services/Idle.qml`: one IdleMonitor per stage (respectInhibitors), `Idle.keepAwake` (IPC) and optionally a
  playing MPRIS player (`Bus.mediaPlaying`, while the media module is on) hold them off; monitors off through `Compositor.powerOffMonitors` (niri action,
  Hyprland `dpms`); the dim is a `lock/DimWindow` per monitor from `lock/IdleDim` while `Idle.dimmed`, lifted in 150 ms
  (OutCubic) on the first input (design v2.1). While dimmed, `island/IdleCountdown` posts the status peek
  "idle" ("Locking in N s", from `Idle.lockAt`) and updates it in place every second
  (`IslandState.updatePeek`); the main monitor's dim leaves the island's hit area (`IslandState.hitRect`)
  unpainted (`lock/DimShade`: a layer mask only stops input), so the peek stays readable; the hole is a
  rectangle, the island's transparent corners in it stay bright.
- Tested: offscreen with a fake compositor lock, the real plugin against a fake logind on a private bus, PAM
  through test services; `nix run .#locktest` (nested niri) before the real session.

## VPN

- One panel for every VPN the user has: a source per backend, shown in `vpn.sources`' order or, with it
  empty, each one found (one not shown looks again when the panel opens, at most every 30 s, never on
  a timer). Each backend is a Scope in `Vpn.qml` (`VpnNm`, `VpnTailscale`, `VpnCommand`: `shown`,
  `present`, its `source` object and its actions); the view keys its lists by row ids and reads each
  row through `Vpn.row(kind, id)`, so a re-list keeps the rows (and what the pointer holds).
- Nothing runs while the module is off; every command but the watchers (nmcli monitor, tailscale debug
  watch-ipn) and a continuous status runs under coreutils' `timeout`; no backend output
  goes to the log (only the kind of a failure and its exit code); secrets go to stdin (`Job.input`),
  never on argv, never into a property of `Vpn` or a settings key.
- NetworkManager: profiles by uuid (never by name), `nmcli monitor` as the trigger (300 ms debounce) plus
  a 60 s poll (30 s open); a missing secret is asked in the panel (the entry ids from nmcli's
  "password for '…' not given" warnings, else `vpn.secrets.password`) and piped as a passwd-file;
  interactive logins (OpenConnect SSO) are left to nm-applet.
- Tailscale: `tailscale up` and `down` always bare (with any flag `up` demands every non-default flag of
  the user's); the exit node by `tailscale set --exit-node=<ip>`; `debug watch-ipn --peer-patches=false`
  as the trigger (1 s debounce), 60 s poll, 5 s/30 s once it gave up. The login link (AuthURL) stays in
  the backend: opened with Launch's `keep: false`, https only, never logged. `check: false` in deps:
  most users have no Tailscale, no start-up warning for it.
- Command source: waybar's custom-module JSON, polled (`vpn.command.interval`) or one long run (0,
  `Supervised`); a bad line keeps the last good state ("No status"); `{server}`/`{state}` fill whole
  argv elements only.

## Server

- `server.sources` is a list of objects by `kind`; sources with the same name merge into one server
  (`ServerModel.merge`: numbers from the first that has them, services concatenated, a failing other
  source adds a note). One `ServerSource` per entry (Instantiator over the parsed `server.sources`
  text, so other settings changes keep them and their CPU memo); each reads every `interval` s while
  the panel shows, `server.background` s while closed (0: never). A failed read keeps the last data,
  `stale` (dimmed). The dock icon is red for down/unreachable/auth/error/missing, never for a stopped
  service.
- local: /proc through FileView (MYELIN_PROC for tests), CPU from two reads diffed (the first read has
  none), `df -P -B1`, `systemctl [--user] is-active -- <units>`. command: waybar-like JSON on the last
  line; output never logged.
- HTTP (prometheus, node): one `ServerHttp` per source (XHR; abort() runs the handler at once, so the
  handler goes first; a 500 ms timer aborts what is past min(interval, 10 s); everything aborted when
  the module goes off or the source goes). Authorization from passwordFile/tokenFile read per request
  (local base64 over UTF-8, Qt.btoa is deprecated); auth only over https or loopback; responseURL's host
  must be the one set, else the source stops (Qt follows redirects with the header). Prometheus queries
  carry SEL where the selector goes, user queries too.
- Glances (API 5, a 404 falls back to 4 for good; v4 uptime is text) and Uptime Kuma (status page names
  every 10th read, newest heartbeat by time per monitor) are written from their docs and source, not
  tried against a live server.

## Design files

The design draft (HTML prototypes from a Claude Design handoff) is not in this repo. Recreate the look, not
the structure. Colours in the draft are replaced by the colour set (libadwaita's colours or the palette).
