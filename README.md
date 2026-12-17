# myelin

A desktop shell for niri and Hyprland in the style of Apple's Dynamic Island, built with
[quickshell](https://quickshell.org). See `PLAN.md` for the idea and the states.

## Install

Every package needs the distro's own Quickshell, recent enough (see Dependencies: the version
and the distros that have it), built against the distro's Qt; myelin brings no Quickshell of its
own.

- Nix: the flake, its package and its NixOS module (see Run).
- Arch: from the AUR, `myelin` (the latest release) or `myelin-git` (the latest commit), e.g.
  `paru -S myelin`. Their files are in `packaging/aur/`.
- Debian and Ubuntu: a package built on the Open Build Service from `packaging/obs/` (the
  `debian/` folder, `myelin.dsc` and the `_service` that downloads the release); its repositories
  are not published yet. It installs only where the distro has Quickshell in the version
  Dependencies names.
- Fedora and openSUSE: no package yet (neither has a recent enough Quickshell); build from source.

The packages' dependency lists, versions and sources come from `packaging/deps.json` and the
`VERSION` file (`packaging/distro.py` writes them; `packaging/README.md` says how to make a
release).

From source, with CMake; the paths are written into the launcher and the unit when configuring,
so set the prefix there (not with `cmake --install --prefix`):

```sh
cmake -B build -DCMAKE_INSTALL_PREFIX=/usr -DMYELIN_FONTS_DIR=/path/to/adwaita-fonts
cmake --build build
sudo cmake --install build                 # or DESTDIR=... for a package
systemctl --user enable --now myelin       # or start it from the compositor (see Run)
```

To build: a C++20 compiler and the packages of Dependencies' build table (xkeyboard-config's
`rules/evdev.xml` is found through pkg-config, else in `/usr/share/X11/xkb/rules`;
`-DXKB_RULES_DIR=` names another folder). To run: the packages in Dependencies (their names on
Arch, Debian and Ubuntu, Fedora); the shell finds its tools on `PATH`. `cmake -LH build` lists the
other settings (`QUICKSHELL`, the quickshell the launcher runs; `INSTALL_QML_PREFIX`, the plugin's
folder).

It installs `bin/myelin` (the launcher: it sets `QS_CONFIG_PATH`, `FONTCONFIG_FILE` and
`QML_IMPORT_PATH` and runs quickshell), the shell in `share/myelin`, the native QML modules in Qt's
own QML folder under the prefix (for `/usr` the system's, e.g. `/usr/lib/qt6/qml`) and the systemd
user unit `lib/systemd/user/myelin.service`. `MYELIN_FONTS_DIR` is a folder with the Adwaita Sans
and Mono font files, e.g. the
[adwaita-fonts](https://gitlab.gnome.org/GNOME/adwaita-fonts) release unpacked (the one
Dependencies' table names): they are copied to `share/myelin/fonts`, for the shell only (see
fonts); without it the shell uses the system's Adwaita fonts, when installed. The licences go to
`share/licenses/myelin`. The lock screen checks passwords through the PAM
service `myelin` in `/etc/pam.d`, else through the one the shell brings (`pam_unix`, see Lock).

The unit starts with `graphical-session.target`, which a niri session (`niri-session`) starts;
Hyprland needs [uwsm](https://github.com/Vladimir-csp/uwsm) or another systemd session setup
for it. The install brings no D-Bus activation file for `org.freedesktop.Notifications`: myelin
holds the name while it runs with the notifications module on. Remove other notification daemons
(mako, dunst, swaync); their activation files would start them when a notification comes before
myelin is up. With the module off from the start (`notifications.enable: false`) myelin never
takes the name, and another daemon can have it (see Notifications).

## Run

```sh
nix run .                                  # start the shell
nix run . -- ipc call island toggle        # Rest notch <-> Normal bar
nix run . -- ipc show                      # list IPC functions
```

The bar's synth needs [cava](https://github.com/karlstav/cava) at runtime; the package puts it on
`PATH`, `nix develop` provides it (it runs only while the bar is open with `bar.synth` on, full `island.motion` and the media module on;
with `bar.synth: false`, `island.motion` other than `"full"` or `media.enable: false` it never runs). Joining new WPA-Enterprise (802.1X) and hidden Wi-Fi networks,
and the connected network's details, need `nmcli` on `PATH` from the system's NetworkManager; it isn't bundled, as it has to match the
running NetworkManager. Without it an Enterprise network says it needs nmcli, the hidden network's form says "nmcli not found"
and the details show none; everything else works. The 802.1X form's Browse… (the CA certificate's file) opens
[zenity](https://gitlab.gnome.org/GNOME/zenity)'s file chooser, through the desktop portal where there is one; the package puts
zenity on `PATH`, `nix develop` provides it; without it there is no Browse… and the path is typed.

From a NixOS config, as a flake input (`inputs.myelin.inputs.nixpkgs.follows = "nixpkgs"`):

```nix
imports = [ inputs.myelin.nixosModules.default ];
programs.myelin.enable = true;
```

This installs `myelin` with what it needs (see Dependencies: the package brings the shell's
tools on its own `PATH`, its Qt image plugins and its fonts, for the shell only; the module
installs the session's tools) and runs it as a
systemd user service in the graphical session
(`graphical-session.target`, restarted on a crash, logs in `journalctl --user -u myelin`). The
service keeps the system's `PATH`, so the system's own tools (see Dependencies) match the
running system. It also turns on `hardware.i2c.enable` (access to `/dev/i2c-*` for ddcutil, see
Brightness; `hardware.i2c.enable = false;` opts out). It creates the PAM service `myelin` the lock
screen checks passwords with (see Lock). It also owns the D-Bus activation of `org.freedesktop.Notifications`: remove other
notification daemons (mako, dunst, swaync) including their D-Bus activation files
(`services.dbus.packages`). With `notifications.enable = false` in `programs.myelin.settings` it
leaves the name alone (for another daemon). Without the module, install `packages.default` and add `spawn-at-startup "myelin"` to niri.

Settings from Nix (see Settings for the keys and how the files layer): the NixOS module's
`programs.myelin.settings` is the system-wide file, `/etc/xdg/myelin/settings.json`; the
home-manager module (`homeModules.default`, also `homeManagerModules.default`) writes a user's own
`~/.config/myelin/settings.json`, which wins key by key. Both take the keys of `settings.json` as a
Nix attribute set, as they are: there is no Nix option per key. The build checks them with myelin's
own settings check (the package's quickshell runs `services/Settings.qml` offscreen in the build) and
fails on an unknown key or a bad value, listing every problem. A view or bar part a list names that
this myelin doesn't have (a module removed since) only gets a warning in the build log: the shell
leaves that name out. A removed module's own keys (its `<module>.enable`, for one) are unknown keys
and fail the build: remove its keys too. A switch reloads them in the running shell.

```nix
# NixOS (configuration.nix or a module of it)
imports = [ inputs.myelin.nixosModules.default ];
programs.myelin = {
  enable = true;
  settings = {
    idle.lock = 600;
    theme.mode = "dark";
  };
};

# home-manager, as a NixOS module: home-manager.sharedModules = [ inputs.myelin.homeModules.default ];
# standalone: modules = [ inputs.myelin.homeModules.default ]; in homeManagerConfiguration
programs.myelin = {
  enable = true;
  settings = {
    island.output = "DP-1";
    clock.time = "h:mm AP";
    bar.right = [ "tray" "battery" ];
  };
};
```

The home-manager module only writes the file; the NixOS module installs and runs the shell. A
hand-written `~/.config/myelin/settings.json` makes home-manager stop (a file in the way): move its
keys into `programs.myelin.settings` and delete it, or let home-manager move it aside
(`home-manager.backupFileExtension`; standalone `home-manager switch -b backup`). The
files from Nix are read-only; the settings page keeps its own changes elsewhere (Settings). After a
switch, the system file is reloaded through the unit's reload (`systemctl --user reload myelin`, run by
the switch when only the settings changed; a new package restarts the unit instead) and the user
file through `myelin ipc --any-display call settings reload` from home-manager's activation. That call reaches
only a shell of the same package: when home-manager's package differs from the running one (a
standalone `home-manager switch` before the system switch), run `systemctl --user restart myelin`.

Key bindings stay in the compositor's config and call the shell over IPC. niri:

```kdl
binds {
    Mod+B { spawn "myelin" "ipc" "call" "island" "toggle"; }
    Mod+D { spawn "myelin" "ipc" "call" "island" "open" "launcher"; }
    Mod+V { spawn "myelin" "ipc" "call" "island" "open" "clipboard"; }
}
```

Hyprland:

```ini
exec-once = myelin
bind = SUPER, B, exec, myelin ipc call island toggle
bind = SUPER, D, exec, myelin ipc call island open launcher
bind = SUPER, V, exec, myelin ipc call island open clipboard
```

IPC (`myelin ipc call island <fn>`): `toggle` (pin the bar open, or close what is pinned),
`open <state>`, `close`, `mode` (the current state), `views` (one line per view, also those
switched off: its name, title, group and `on` or `off`, separated by tabs; the names `open`
and `dock.sections` take; a module's panel is switched by its module's `<module>.enable`),
`dismissPeek` (ends the peek showing; a
notification stays in the history, see Peeks).
`myelin ipc call settings <fn>`: `reload` re-reads every settings file (overrides.json too); `get
<key>` prints the value as JSON, a tab and the layer it comes from (`override`, `user`, `system` or
`default`); `set <key> <value>` changes it as the settings page does (the value as JSON; for a text
or choice key also as it is), `reset <key>` takes a key out of overrides.json (also one no module has
any more), `resetAll` empties it, `changes` prints one key, a tab and its JSON per line. `set`,
`reset` and `resetAll` print nothing, or why not (a list, a `settings.*` key, an unknown key, a
value its rule refuses, `settings.overrides` false, a broken overrides.json).
`myelin ipc call bluetooth <fn>` answers an open Bluetooth pairing request: `accept`, `reject`,
`submit <code>` (a passkey or PIN). The target exists only while the network module is on
(`network.enable`).
`myelin ipc call media <fn>` controls the media view's current player: `toggle`, `next`,
`previous`. The target exists only while the media module is on (`media.enable`).
`myelin ipc call volume <fn>`: `up`, `down`, `set <percent>`, `mute`; see the sound view below. The
target exists only while the sound module is on (`sound.enable`).
`myelin ipc call brightness <fn>`: `up`, `down`, `set <percent>`, `kbdUp`, `kbdDown`, `get`; see
Brightness. The target exists only while the display module is on (`display.enable`).
`myelin ipc call wallpaper <fn>`: `set <path>`, `next`, `previous`, `random`, `get` (the image's
path), `setOutput <path> <output>` (only with `wallpaper.perScreen`); see Wallpaper. The target
exists only while the wallpaper module is on (`wallpaper.enable`).
`myelin ipc call lock <fn>`: `lock`, `isLocked`; there is no unlock (see Lock).
`myelin ipc call tray list`: one line per tray item, its id and title separated by a tab, the
names `tray.hide` takes (hidden items too). The target exists only while the tray module is on
(`tray.enable`).
`myelin ipc call idle <fn>`: `keepAwake` (no idle stage runs until `allowSleep` or a restart),
`allowSleep`, `toggle` (the power panel's Awake is the same switch); see Idle.
`myelin ipc call notifications <fn>`: `dismissLatest`, `invokeLatest` (its default action, else
its first), `clear`, `open` (the notifications view), `dnd` (toggle Do not disturb like the
view's switch: on for `notifications.dnd.duration`), `dndOn <minutes>` (0: until turned off),
`dndOff`, `dndStatus`. "Latest" is the notification on the peek, else the newest in the history.
The target exists only while the notifications module is on (`notifications.enable`).

States for `open`: `bar` and the views listed in `shell/registry/Views.qml` and the modules'
panels (`island views` prints them, also those that are off): `launcher`, `clipboard`, `network`,
`sound`, `media`, `wallpaper`, `notifications`, `power`, `tray` (the tray items the bar has no room
for), `settings` (the settings page) and the others; `rest` closes. `mode` may also answer `peek`: the compact
view of one event (a volume or brightness key, a status change, a notification, a Bluetooth
pairing request) that closes on its own (a notification without a timeout stays until clicked or
dismissed, a pairing request until answered); `open peek` is refused. A state that is off
(a module's panel with `<module>.enable`) is refused with a warning in the log
and has no dock icon; one turned off while open closes. Every state that is on has an icon in
the dock under the bar, in sections with a divider between them (`dock.sections` sets the
sections and the order); the tray list has no icon unless `dock.sections` lists `tray`. A
customised `dock.sections` shows only what it names: a module's panel added
later has no icon until the list names it. The bar's free space takes no clicks, only its parts: a
workspace dot focuses its workspace, and the wheel anywhere over the dots' zone goes to the
previous or next workspace (one per notch, 150 ms apart, stopping at the ends); the keyboard
layout's short name switches to the next layout on a click and to the next or previous one on
the wheel (one per notch, 150 ms apart, wrapping around); a tray icon
activates on a click, secondary-activates on a middle click, opens its menu on a right click and
passes the wheel to its app; `+n` opens the tray list; the mic glyph opens Sound; the battery
opens Power.
The other monitors get only a small notch with their own workspaces' dots (no bar, no peeks, no
panels): the dot under the pointer grows (the active one keeps its size), a click focuses the
workspace of the dot nearest to it, and the wheel over the notch steps through them as on the
bar. While a state is pinned on the island's monitor, the first click on another monitor only
closes it (the click catcher takes it), the next one reaches the notch.
A click on a dock icon opens its panel, switches to it from another one, and on the open one's
icon folds back to the bar; right and middle clicks do nothing. With a panel open, scrolling over
the dock steps to the previous or next panel in the dock's order (one per wheel notch, stopping at
the ends), and Ctrl+Tab / Ctrl+Shift+Tab do the same with the keyboard, wrapping around (also from
a text field; a panel without a dock icon goes to the first or last). The bell's badge counts up to
99+ and pulses once when a notification arrives while the bar or a panel is open.
The bar's centre is the island's only tooltip, the caption slot (`bar.caption`): after 250 ms on
a dock icon, a workspace dot, the clock, the keyboard layout, the battery, the mic glyph, a tray
item, `+n` or a media title cut short, its name (and its one fact: the workspace's windows,
"Workspace 3 · 2 windows"; the date and week; the layout's full name; the battery's time left; the
apps recording, "in use by Discord"; the tray tooltip's first line; "6 more") shows there in
place of the clock, elided to the room between the side zones; moving to another item swaps it at
once, and the clock returns 400 ms after the pointer left. The bar keeps its width.

The sound view has the volume of the default output with a mute button; under it the output as
a chip (its kind: speakers, headphones or a display's; its name; a Bluetooth output's battery)
that opens the outputs inline to switch the default to, and the apps playing audio, one row per app
(a browser's tabs share one) with its icon, its mute button beside the slider and its own volume;
a muted app is dimmed. A right click on an app's row opens "Play on" under it, the outputs with the
one the app plays on checked: a pick moves the app's streams there (as
`pw-metadata <stream id> target.object <output's object.serial>` does; WirePlumber remembers it
for the app), the default output lets them follow the default again. Without `pw-metadata` or with
one output there is no Play on; a stream that refuses to move (`node.dont-move`) stays where it
is. While an app records from a microphone (a level meter or a filter idling on it doesn't
count), "Microphone" shows under the chip with the apps' names ("in use by
Discord") and the default input's volume and mute button, and the bar's tray a mic glyph
(`sound.mic`; with the tray module). The outputs and the apps
scroll on their own within the panel's height. The output sliders go up to `sound.max` (above
100 % boosts, with a mark at 100 %) and every slider moves by `sound.step` per wheel tick or arrow
key; on the open panel Up and Down move between the sliders, Left and Right change the focused
one and `m` mutes it. The volume keys call myelin, which sets the volume and peeks it (replacing
`wpctl` binds; with the sound panel open its slider moves instead). The view, its dock icon, the
`volume` IPC target, the volume and output peeks and the bar's mic glyph are the sound module
(`sound.enable`). niri:

```kdl
binds {
    XF86AudioRaiseVolume allow-when-locked=true { spawn "myelin" "ipc" "call" "volume" "up"; }
    XF86AudioLowerVolume allow-when-locked=true { spawn "myelin" "ipc" "call" "volume" "down"; }
    XF86AudioMute allow-when-locked=true { spawn "myelin" "ipc" "call" "volume" "mute"; }
}
```

Hyprland (`bindel`: repeats while held, works while locked):

```ini
bindel = , XF86AudioRaiseVolume, exec, myelin ipc call volume up
bindel = , XF86AudioLowerVolume, exec, myelin ipc call volume down
bindl = , XF86AudioMute, exec, myelin ipc call volume mute
```

IPC (`myelin ipc call volume <fn>`), on the default output: `up` and `down` step by `sound.step`
percent as the sliders do (no further than `sound.max`), `set <percent>` sets the volume (0 to
`sound.max`), `mute` toggles mute. A key that changes nothing (up at the top) still peeks the
volume.

The media view is one card: the cover art (a click focuses the player's window and closes the
island), the title (while it doesn't fit it scrolls slowly to its end and back, pausing at each end;
not with `island.motion` "reduced" or "off", where it is cut short and the pointer on it shows it
whole in the bar's caption slot), artist · album, and a bar with the elapsed and total time (a click
or drag seeks, when the player allows it; the pointer on it shows the time under it); a stream
without a length shows a LIVE tag instead (a length that drops out holds while the track stays the
same, and 3 s after it changed), as does one that plays on at its length for 3 s (a radio that
reports its running time as its length) until the place is inside the track again. Under it the
player's name and previous, play/pause and next; what the player can't do is dimmed. With more than
one player the name gives way to a chip per player (`media.players` of them; the rest behind a `+n`
chip that opens them as a list), which picks the one the view and `myelin ipc call media` control; a
dot marks a player playing in the background. The current player is the one last used (picked, or an
action from the view or the IPC target) or that last started playing. `media.ignore` hides players by
name; playerctld, which only stands for another player, is never shown. On the open panel Space plays
or pauses, Left and Right seek 5 s, Shift+Left and Shift+Right go to the previous and next track, and
Tab makes the next player current. Media keys stay compositor binds: `playerctl play-pause` keeps
playerctl's own choice of player, `myelin ipc call media toggle` follows the view's. niri:

```kdl
binds {
    XF86AudioPlay allow-when-locked=true { spawn "myelin" "ipc" "call" "media" "toggle"; }
    XF86AudioNext allow-when-locked=true { spawn "myelin" "ipc" "call" "media" "next"; }
    XF86AudioPrev allow-when-locked=true { spawn "myelin" "ipc" "call" "media" "previous"; }
}
```

The power view has the battery's line on top while a battery is present (a laptop's; with
`bar.battery` `"always"` also another power source UPower reports, and it stays with `"off"`): its
level, red below `battery.low` on battery, and UPower's estimate, "about 3 h 10 min left" or
"charging · full in about 40 min" (without one nothing on battery, "on AC" plugged in); a laptop
battery falling below `battery.low` on battery also posts a critical notification, once per discharge (with or
without the panel or the bar's battery part; see `battery.low`). Under it
the power profiles of power-profiles-daemon (Saver, Balanced, Performance, each with its glyph; a
profile the machine lacks drops out, without the daemon there is no switcher), then the tiles
`power.actions` names, in its order (by default all six: Awake, Lock, Sleep, Restart, Shut down,
Log out; `[]` leaves no row). Awake is `myelin ipc call idle toggle`: lit while on, it holds every
idle stage off (see Idle) until it is switched off or the shell restarts; the panel stays open, and
the pointer on it shows "Keep awake · on" (or off) in the bar's caption slot. A click on any other
tile closes the island and runs it; Restart, Shut down and Log out ask first, as `power.confirm`
says: `"hold"` (the default) runs once the tile is held for 600 ms (the label says Hold while a ring
fills around the glyph; letting go or leaving the tile first cancels), `"twice"` turns the label into
a red Again for 2 s and the second click runs, `"off"` runs on the first click. Keys: Left and Right
move between the tiles (nothing is focused on opening; they stop at the ends), Up goes to the
profiles (whose Left and Right pick one) and Down back; Enter uses the focused tile (held, or
pressed twice, as the click would be; a held key's repeats count for nothing), L locks at once, 1 2
3 pick the profiles shown, by place; F1 or `?` lists the keys. Closing the panel, an arrow key, the
key help or a change of `power.confirm` or `power.actions` ends a hold or an Again; the pointer and
Enter holding at once end both holds.

A state opened by IPC or a click is pinned: it takes the keyboard, closes on Escape or a click
anywhere outside it, and closes on its own `island.closeDelay` after the pointer left it, unless a
text field, a Bluetooth pairing prompt or a tray menu is open (with `island.closeDelay: 0` it never
closes on leave: only Escape, a click outside or its action done close it). While a window the
island opened has the keyboard (the file chooser of the network panel's Browse…), the island steps
out of its way: not drawn, no keyboard, no clicks, and it doesn't close on its own or on a click
outside; it shows again as it was when that window closes. Hovering the top edge opens the bar
without the keyboard (`island.hover.delay` ms after the pointer got there); it closes
`island.hover.leave` ms after the pointer leaves the island (bar, dock and an open panel count
as one area). With `island.hover.open: false` the pointer
opens nothing: only keybinds, IPC and peeks open the island.

A keybind pressed while another monitor has the focus moves the focus to the island's monitor (niri
gives the island the keyboard only there), and the cursor with it: to that monitor's centre, or with
niri's `warp-mouse-to-focus` to its window. When the island closes (Escape, a pick, a launch,
auto-close, a click outside on the island's monitor) the focus and the cursor go back at once to the
monitor and window that had the focus, so a clipboard paste lands there, and an app started from the
launcher opens on that monitor (the island closes before the launch; niri opens a new window on the
focused monitor). A click on another monitor, or a bind that moved the focus meanwhile, keeps the
focus where it went.

A fullscreen window (a video, a game) on the island's monitor hides the rest notch: nothing to see,
hovering the top edge opens nothing. Peeks over it follow `peek.fullscreen` (see Peeks; a
Bluetooth pairing request peeks like a critical notification), and a keybind or a pairing request
that needs a code typed (when the network module and `bluetooth.enable` are on) opens the island as usual; once closed it is hidden again. A side monitor's notch hides the same way.
On niri this follows the window that last had the focus on that monitor: a floating window focused
over the fullscreen one shows the notch, and windowed fullscreen (`toggle-windowed-fullscreen`)
counts as fullscreen. Off with `island.fullscreen.hide: false`.

<!-- deps: generated by packaging/deps.py from packaging/deps.json; edit the table, not this section -->

## Dependencies

What myelin runs or loads, from `packaging/deps.json` (`nix run .#update-deps` rewrites this
section). The Nix package and the NixOS module bring all of it except the system's own tools;
the AUR and Debian packages depend on the required packages and recommend the optional ones.
At start the shell looks up the commands it runs and logs one warning per package with a
command missing, naming what goes without it.

| Package | For | Without it | Arch | Debian, Ubuntu | Fedora |
|---|---|---|---|---|---|
| quickshell 0.3.2 or later, required | runs the shell (built against the same Qt as myelin's plugin) | nothing runs | `quickshell` | `quickshell` | `quickshell` |
| qtquick-layouts (`QtQuick.Layouts`), required | the island's rows, columns and grids | the shell doesn't start | `qt6-declarative` | `qml6-module-qtquick-layouts` | `qt6-qtdeclarative` |
| qtquick-shapes (`QtQuick.Shapes`), required | the island's outline and the icons | the shell doesn't start | `qt6-declarative` | `qml6-module-qtquick-shapes` | `qt6-qtdeclarative` |
| qtquick-effects (`QtQuick.Effects`), required | the island's shadow and the tray icons' tint | the shell doesn't start | `qt6-declarative` | `qml6-module-qtquick-effects` | `qt6-qtdeclarative` |
| qt-labs-folderlistmodel (`Qt.labs.folderlistmodel`), required | listing the wallpaper folder | the shell doesn't start | `qt6-declarative` | `qml6-module-qt-labs-folderlistmodel` | `qt6-qtdeclarative` |
| cava (`cava`), optional | the bar's synth (its audio spectrum) | the bar's synth stays hidden | `cava` | `cava` | `cava` |
| qalc (`qalc`), optional | the launcher's calculator | the launcher calculates nothing | `libqalculate` | `qalc` | `qalculate` |
| cliphist (`cliphist`), optional | the clipboard history | the clipboard history keeps nothing | `cliphist` | `cliphist` | `cliphist` |
| wl-clipboard (`wl-copy`, `wl-paste`), optional | the clipboard history (watching, copying and pasting) | the clipboard history keeps nothing and copies nothing | `wl-clipboard` | `wl-clipboard` | `wl-clipboard` |
| wtype (`wtype`), optional | pasting a clipboard entry (it types the paste keys) | a clipboard pick is copied, not pasted | `wtype` | `wtype` | `wtype` |
| coreutils (`timeout`, `env`, `sleep`, `df`), required | the clipboard history's script, starting apps from the launcher, the VPN and Server panels' commands (timeout) and the Server panel's local disk (df) | the clipboard history breaks, the launcher starts nothing and the VPN and Server panels run no command | `coreutils` | `coreutils` | `coreutils` |
| grep (`grep`), required | the clipboard history's script | the clipboard history breaks | `grep` | `grep` | `grep` |
| ddcutil (`ddcutil`), optional | external monitors' brightness (DDC/CI) | external monitors get no brightness slider | `ddcutil` | `ddcutil` | `ddcutil` |
| dconf (`dconf`), optional | GNOME's style and accent colour (theme.source "gnome") | the GNOME colours stay dark with the blue accent | `dconf` | `dconf-cli` | `dconf` |
| qtimageformats, optional | webp and tiff wallpapers | webp and tiff wallpapers don't load | `qt6-imageformats` | `qt6-image-formats-plugins` | `qt6-qtimageformats` |
| kimageformats, optional | avif, jxl and heif wallpapers | avif, jxl and heif wallpapers don't load | `kimageformats` | `kimageformat6-plugins` | `kf6-kimageformats` |
| adwaita-fonts, required, bundled (50.0) | the island's default fonts (Adwaita Sans and Adwaita Mono), for the shell only | the island's text falls back to another font | `adwaita-fonts` | `fonts-adwaita-sans` | `adwaita-sans-fonts`, `adwaita-mono-fonts` |
| libnotify (`notify-send`), optional | notify-send, for scripts and the user (the shell is the notification daemon; it never runs it) | no notify-send | `libnotify` | `libnotify-bin` | `libnotify` |
| xdg-terminal-exec (`xdg-terminal-exec`), optional | the launcher's apps that run in a terminal (launcher.terminal's default) | the launcher can't start apps that need a terminal | `xdg-terminal-exec` | `xdg-terminal-exec` | `xdg-terminal-exec` |
| xdg-utils (`xdg-open`), optional | links in notifications, Open file on the settings page and the VPN panel's Tailscale login page | links in notifications and the Tailscale login page open nothing; the settings page offers Copy in place of Open file | `xdg-utils` | `xdg-utils` | `xdg-utils` |
| pw-metadata (`pw-metadata`), optional | Play on: move one app's stream to another output | the Play on menu is hidden | `pipewire` | `pipewire-bin` | `pipewire-utils` |
| findutils (`find`), required, the system's | pruning the notification history's images | old notification images stay on disk | `findutils` | `findutils` | `findutils` |
| tailscale (`tailscale`), optional, the system's | the VPN panel's Tailscale section | no Tailscale in the VPN panel | `tailscale` | - | `tailscale` |
| networkmanager (`nmcli`), optional, the system's | the network panel's Wi-Fi (NetworkManager), joining WPA-Enterprise and hidden networks (nmcli) and the VPN panel's VPN profiles | no WPA-Enterprise or hidden networks to join, no details of the connected Wi-Fi network, no NetworkManager VPN profiles in the VPN panel | `networkmanager` | `network-manager` | `NetworkManager` |
| zenity (`zenity`), optional | Browse… for the 802.1X CA certificate (a file chooser) | no Browse button; the CA file's path is typed | `zenity` | `zenity` | `zenity` |
| systemd (`systemctl`, `busctl`, `systemd-run`, `systemd-cat`), required, the system's | suspend and power off, brightness through logind, power profiles, apps started in their own scope, and the Server panel's local units | no suspend or power off, no built-in display brightness, apps end with the shell, and the Server panel's local units show as unknown | `systemd` | `systemd` | `systemd` |

- quickshell: Recent enough in Arch and in Debian forky and sid; too old or missing elsewhere so far: Debian 13 (trixie-backports has 0.3.0), Ubuntu 26.10 (0.3.0), Ubuntu 26.04 LTS and Linux Mint (none), Fedora 44 and 45 (a 0.2.1 snapshot), openSUSE (none). No upper bound: a newer Quickshell is expected to work.
- cliphist: Debian 13 has 0.5.0 and Ubuntu 24.04 0.4.0 (myelin is tested with 0.7.0).
- ddcutil: Needs read and write access to /dev/i2c-* (the i2c-dev kernel module; on NixOS hardware.i2c.enable, which the NixOS module turns on).
- kimageformats: Ubuntu 24.04 has only the Qt 5 build (kimageformat-plugins); the Qt 6 one from 26.04 on.
- adwaita-fonts: Debian and Ubuntu package only Adwaita Sans (Debian from forky on, Ubuntu from 26.04 on).
- xdg-terminal-exec: Ubuntu 24.04 has a 2023 snapshot.
- tailscale: The tailscale command must match the running tailscaled (the system's own). Debian and Ubuntu: Tailscale's own repository (pkgs.tailscale.com); Fedora: in the distribution.
- zenity: zenity 4 (GTK 4) opens the desktop portal's file chooser with GDK_DEBUG=portals, zenity 3 (GTK 3, Ubuntu 22.04) with GTK_USE_PORTAL=1; the shell sets both. Without a portal GTK's own chooser.

To build, besides a C++20 compiler (the AUR and Debian packages bring these):

| Package | For | Arch | Debian, Ubuntu | Fedora |
|---|---|---|---|---|
| cmake | configures, builds and installs myelin (the version CMakeLists.txt asks for) | `cmake` | `cmake` | `cmake` |
| ninja | the build tool the packages use | `ninja` | `ninja-build` | `ninja-build` |
| python3 | writes the shell's generated files when building | `python` | `python3` | `python3` |
| pkg-config | finds xkeyboard-config's folder, and wayland-client and xkbcommon for the native QML modules | `pkgconf` | `pkgconf` | `pkgconf-pkg-config` |
| xkeyboard-config | the keyboard layouts' short names (its rules/evdev.xml) | `xkeyboard-config` | `xkb-data` | `xkeyboard-config-devel` |
| qtbase | the native QML modules (Qt Core, Gui and D-Bus; the Qt your Quickshell is built against) | `qt6-base` | `qt6-base-dev` | `qt6-qtbase-devel` |
| qtdeclarative | the native QML modules (Qt Qml; the Qt your Quickshell is built against) | `qt6-declarative` | `qt6-declarative-dev` | `qt6-qtdeclarative-devel` |
| wayland | the native QML modules (wayland-client: the seat's keyboard, for Caps Lock on the lock screen) | `wayland` | `libwayland-dev` | `wayland-devel` |
| libxkbcommon | the native QML modules (xkbcommon: the keymap's Caps Lock modifier, for the lock screen) | `libxkbcommon` | `libxkbcommon-dev` | `libxkbcommon-devel` |

<!-- deps: end -->

## Peeks

An event shows for a moment as a peek over the rest notch: a volume, brightness or keyboard light
key, a status change (the default output or the keyboard layout switched, the idle countdown to
the lock), a notification, or a Bluetooth pairing request. One peek shows at a time
(`island/Peeks.qml` holds the rules).

- How it looks: a key's peek is an icon, the level as a slider and its value; a repeat key moves the
  fill in place (muted: a grey fill, the struck speaker and "Muted"). A status peek has the same
  shape with text in place of the slider: "WH-1000XM4 · now playing here" (headphones or a
  speaker), "Keyboard layout · English (US)". A notification's peek is wider:
  a lead (its picture, else its app's icon, else a glyph: a battery for a power notification, the
  Bluetooth sign for a Bluetooth one, else a bell), "App · Summary" (red when critical), one line of
  the body, and a right slot, the only part that changes: a progress bar, `+n` for the peeks waiting
  behind it, or, while the pointer is on it, its first two actions as buttons (the default one
  primary; one without a label reads "Open"). The pairing peek is as wide: the Bluetooth sign,
  "Bluetooth · Pixel 8 wants to pair", the code spaced in threes and its answers as buttons (see
  Bluetooth pairing below). A peek taking the place of one of the same size swaps its content in
  place (a short cross-fade); one of another size reshapes the island.
- More notifications waiting than `peek.collapse` (3) collapse into one summary peek when the next
  one would show: "4 new · Signal, Thunderbird" and the newest one's line. It counts them live
  (new ones join it). A click opens the notifications view; when it times out or is dismissed
  (scroll up, middle or right click) they stay in the history only. Pushed aside (a key, a critical
  notification) it comes back afterwards with the time it had left. Critical notifications never
  collapse, nor with `notifications.popups: "replace"`. `peek.collapse: 0` never collapses.

- Which first: a Bluetooth pairing request, then a critical notification, then a normal one,
  then a low one; within a kind, in the order they came. A volume, brightness or keyboard light
  key shows at once, also over a critical notification or a pairing request, and updates in place
  while the key repeats; it never waits (one that can't show now is dropped). A status peek never
  waits either: it takes the place of a key's or another status peek or of a normal or low
  notification, and is dropped over a pairing request or a critical notification. A higher peek
  pushes the one showing aside; that one comes back afterwards with the time it had left (at least
  1 s), or its whole time if the pointer was holding it. A
  notification of the same kind waits its turn (`notifications.popups: "replace"`: it replaces the
  one showing, a non-critical one never a critical one).
- How long: a key's peek `peek.hold.level` (1.2 s) after the last key, a status peek
  `peek.hold.status` (1.5 s), a pairing request until it is answered or cancelled (a code shown to
  type on the device: at most 60 s). A notification's comes from
  `notifications.timeout` by urgency: normal 5 s, low 2.5 s, critical until clicked (there is no
  separate peek hold for notifications); an app's own timeout wins
  (`notifications.respectAppTimeout`). The pointer on a peek holds it; it gets its full time again
  when the pointer leaves.
- While the bar or a panel is open nothing peeks: a key only moves the open slider, a status
  change is dropped, a pairing request switches to the network view, and a
  notification goes straight to the history (unread; the bell's badge pulses). Opening the island
  sends the notifications waiting, and one on the peek it pushed aside, to the history too.
  Critical ones still peek once the island is back at rest. `peek.whileOpen: "after"` keeps them
  waiting until then instead.
- Do not disturb silences notifications only (critical ones still peek with
  `notifications.dnd.allowCritical`); keys, status changes and pairing requests still peek.
- A fullscreen window on the island's monitor (with or without `island.fullscreen.hide`):
  `peek.fullscreen: "quiet"` lets only keys, critical notifications and pairing requests peek.
  The other notifications wait (status changes are dropped); once the window is gone, those that
  came within `peek.fullscreenWait` (300 s) peek, older ones stay in the history only (the bell
  counted them). `"all"` lets every notification but low ones and status changes peek too,
  `"none"` nothing (critical ones and pairing requests wait). A low notification never peeks over
  a fullscreen window.
- A click on a notification peek runs its default action (else its first; `peek.click: "panel"`
  skips the action); without actions it opens the state its `notifications.clickOpens` rule names
  (niri's screenshot notification: the clipboard, where the image is, while the clipboard module is on), else the notifications
  view with that notification selected. A click on a volume key's peek or the output peek opens the sound view, on a brightness
  key's peek the display view, on the pairing peek (not on its buttons) the network view, on the layout peek it only ends it. A clicked notification is
  seen and doesn't peek again. Scrolling up over a peek (one notch; the direction the wheel or the fingers move,
  also with natural scrolling) or a middle click ends it and keeps the notification in the history;
  scrolling down does nothing, so a scroll meant for the window below never acts. A right-click
  dismisses a notification (out of the history too); `myelin ipc call island dismissPeek` ends the
  peek and keeps it in the history. The pointer passing over a peek takes no focus and never grows
  it.
- `peek.level: false` turns the keys' peeks off; `peek.status: false` the status peeks;
  `peek.notifications: false` keeps notifications in the history only (critical ones still peek).
- The output peek: the default output switched to another device, once the new one stayed the
  default for half a second: a headset connected, or an output picked in another mixer. Not at
  start, not after a PipeWire restart, not when the output before went away (a headset turned
  off, or a Bluetooth headset switching profiles: its output is made anew), not for an output
  picked in the sound view. The layout peek: the compositor switched the keyboard layout (a key;
  the bar's layout part switches it with the bar open, so nothing peeks then), with more than one
  layout; never when the compositor connects or re-reads the layouts. The idle peek: the seconds
  to the lock while the idle dim is up (see Idle).
- The waiting notifications are not kept across a restart: afterwards they are only in the history.

### Bluetooth pairing

With the network module on (`network.enable`), `bluetooth.enable` and `bluetooth.agent`, the shell
answers BlueZ's pairing requests. With the island closed (at rest or showing a peek) a request peeks, answered
right there:

- a code to confirm (a phone pairing): "Bluetooth · Pixel 8 wants to pair", "Code 482 913",
  Reject / Pair;
- a device pairing from its side: "Bluetooth · Pixel 8", "Wants to pair", Reject / Allow; a
  paired device asking for a service: "Wants to use a service", Reject / Allow;
- a code shown to type on the device (a keyboard): "Type 019 283 on it", the digits typed so far
  lit, Cancel only (it stops the pairing). It leaves after 60 s at most; the request stays in the network
  view.

The peek stays until the request is answered (here, by IPC or in the network view) or BlueZ
cancels it, also in Do not disturb and over a fullscreen window under `peek.fullscreen` `"quiet"`
and `"all"` (under `"none"` it waits until the window is gone). A key's peek shows over it for a
moment; a status change over it is dropped; it pushes a
notification aside (a critical one too), which comes back after, but never one the pointer is on:
it waits until the pointer leaves. Its buttons (and a click on it) take clicks only once it has
shown for half a second (dimmed until then; again for a new request), so a click meant for what was
there before, a notification's action button in the same place, never pairs. A click on the peek (not on a
button) opens the network view on it; when that closes with the request still open, the peek
comes back. Scrolling up, a middle or right click dismiss the peek only: the request stays open
in the network view until BlueZ gives up. A code typed here (a passkey or PIN, a car kit, a TV)
opens the network view on its Bluetooth part instead (typing needs the keyboard), and so does any
request while the bar or a panel is open.

In the network view the request sits at the top of the Bluetooth tab, the devices under it: "Pixel 8
wants to pair" with the code to confirm, "Type on Keychron K3" with the code to type there (the
digits typed so far lit), "Code for Smart TV" with a Code field (a passkey takes digits only; a
legacy PIN takes 1 to 16 letters, digits or signs, ASCII only), "Pixel 8 wants to connect" with
the service it asks for (Audio, Calls, Contacts and other common ones; an unknown service has no
line). Enter in the field answers, Esc rejects.

## Notifications

Myelin is the notification server (org.freedesktop.Notifications). Only one server can own that
name, so mako (or dunst, swaync) has to go entirely: remove it from the config, including its
D-Bus activation file (`fr.emersion.mako.service`, which starts mako again whenever no server is
running, and then myelin never gets the name). Check with

```sh
gdbus call --session --dest org.freedesktop.Notifications --object-path /org/freedesktop/Notifications \
  --method org.freedesktop.Notifications.GetServerInformation
```

which should answer `('quickshell', 'quickshell', …)`.

All of this is the notifications module (`notifications.enable`): the server, the notifications'
peeks, the view with the dock's bell, the history and its files, the `notifications` IPC target,
and the shell's own notifications (a launch that failed, a Wi-Fi join that failed with the network
view closed, a low battery). `notifications.enable: false` leaves notifications to another daemon (mako, dunst):
the shell then never takes the name, and its own notifications go nowhere. The keys
`peek.notifications`, `peek.whileOpen`, `peek.collapse` and `peek.fullscreenWait` (and the
notifications' classes in `peek.fullscreen`) do nothing without it. Turned off while the shell
runs, nothing reaches the shell any more, but the name stays the shell's until it restarts
(Quickshell holds it once taken): notifications sent meanwhile are dropped.

- A new notification peeks over the rest notch: its picture (or app icon, or a glyph), app,
  summary, one line of the body and a progress bar (the `value` hint). Which one peeks when, how it
  looks and what the pointer does with it: see Peeks.
  At most 32 wait. Critical ones stay until clicked or dismissed.
- Everything goes to the history (the notifications view), also while a peek isn't shown. The
  dock's bell counts what hasn't been seen; opening the view marks all as seen and drops the
  peeks still waiting. Clear all sits at the right end of the row under Do not disturb. The
  newest come first, critical ones too (`notifications.history.criticalFirst` puts critical ones
  first). The view groups by app (`notifications.history.group`): each app is a card, its header
  with the app's icon and name, and with more than one entry ` · n` and a chevron that opens the
  group; closed it shows the group's first entry. An entry shows the notification's picture (or
  nothing: the app's icon is on the header), the summary on one line (red for a critical one),
  two lines of the body with its links (http, https, mailto open with `xdg-open`, started like a
  launched app, see Launcher), a progress bar with its percent and its age. The pointer on an
  entry shows × (dismiss) in place of its age, on a group header the buttons Mute (a struck bell)
  and Clear (×, the whole app) before its chevron.
  Not grouped, one list without cards, with the app's name before each summary.
- One entry is selected: the first when the view opens, or the one whose peek was clicked (its
  group opens). It shows four lines of the body and, while the app's notification lives, its
  actions as buttons (the default one primary). The selection fill shows once a key or a click on
  an entry came: the first Up or Down, or a click on that entry, only shows it. Up and Down move
  the selection, Right and Left open or close its group, Enter runs its default action (without one: what its
  `notifications.clickOpens` rule names), Delete dismisses it, Shift+Delete clears its app, `m`
  mutes its app, F1 or `?` shows the keys. A click selects an entry and a click on the selected one
  (once its fill shows) acts like Enter (`notifications.history.click: "action"`: the first click
  acts); a link in its text opens without either. The selection stays
  on its entry while others arrive; a dismissed one passes it to the next.
- Do not disturb is the view's first row (or IPC `dnd`): it says its state ("Off", "On until
  10:41", "On until turned off"), its switch turns it on until turned off, or for
  `notifications.dnd.duration` minutes when that is set. Under it a button per
  `notifications.dnd.steps` ("+1h", "+3h") adds that time to its end (from now while it is off
  or on until turned off), "−1h" before them takes the first step off the end (only while it is
  on with an end; an end at or before now turns it off), with `notifications.dnd.morning` set
  "Until 08:00" turns it on until the next such time, and ∞ keeps it on until turned off. While
  it is on the dock's bell shows a moon (its count stays). No peeks meanwhile, critical ones
  excepted; the history still fills. A timed one ends on the next minute after its time, also
  after a suspend or a restart.
- Muted apps (from the view, keyed by desktop entry, else app name) go to the history without a
  peek, critical ones too; the view's last row, "Muted · n apps", opens their list with Unmute
  (each app's name and icon from its newest notification, else its desktop entry).
- An app that updates its notification (replaces_id) updates it in place, on the peek too; new
  text moves it to the top of the history, unless it carries a progress value (a download keeps
  its place). A notification with the same stack tag (`x-canonical-private-synchronous`,
  `x-dunst-stack-tag`) from the same app replaces the earlier one. The same notification again
  within `notifications.dedupeWindow` is dropped.
- Transient notifications peek but stay out of the history.

Files (they hold message texts: codes, chats). The folders are made 0700 and the files 600:

- `$XDG_STATE_HOME/myelin/notifications.json` (else `~/.local/state/myelin/`): the history,
  across restarts and reloads (entries restored from it have no action buttons).
  `"notifications": { "history": { "persist": false } }` keeps the history in memory only and
  deletes this file and the image cache.
- `$XDG_STATE_HOME/myelin/notifications-state.json`: Do not disturb and the muted apps, kept
  whatever `history.persist` says.
- `$XDG_CACHE_HOME/myelin/notification-images/` (else `~/.cache/myelin/`): a 96 px copy of each
  entry's image, saved when it arrives (image data dies with the notification, screenshot tools
  overwrite their file); deleted with its entry.

## Launcher

`myelin ipc call island open launcher` (bind it to a key, see above) opens a search over the
installed apps (their desktop entries; hidden ones left out), case and accents ignored. The
order, best first:

1. the name is what is typed,
2. the name starts with it,
3. a word of the name starts with it,
4. its letters in order in the name (`ffx` finds Firefox),
5. the generic name ("browser"),
6. the keywords (they match but are never shown),
7. the desktop id or (from 3 letters on) the comment or the start of a category,
8. the program the entry runs (its `Exec` line, past `env`, `flatpak run` and `VAR=value`),
9. the start of a word of the name with a small typo (one edit, two from 8 letters on).

Among apps that match equally well, the one with the higher frecency comes first: every launch
counts, half as much after `launcher.frecency` days (14), so an app used a lot long ago gives
way to one used this week. Then the one with more of its name typed (the shorter name), then by
name. An empty field lists all apps by frecency, the first one selected.

The panel is the field and rows, nothing else. Each row has the app's icon, its name and, on
the right in a lighter colour, its generic name ("Web Browser"); the letters the search matched
are lit in the accent colour (the matched run, or each letter of a letters-in-order match), on
the name or else on the generic name. A long generic name shrinks first, down to 40 % of the
row, then the name is cut short. `launcher.rows` (8) rows show, never more than the panel's
height allows; the rest scrolls, with a fade where the list is cut, and the panel grows and
shrinks with the results. Nothing matching shows "No apps match".

| Key | Apps | Calculator | Command |
|---|---|---|---|
| Up/Down | move, wrapping round at the ends | | move through Recent, wrapping |
| Ctrl+J/Ctrl+K, Ctrl+N/Ctrl+P | move, stopping at the ends | | move through Recent |
| PageUp/PageDown | move by a page | | move by a page |
| Enter | open the app, the island closes | copy the result, the island closes | run the command, the island closes |
| Shift+Enter | open the app on a new empty workspace | copy the result, the island stays | run the command in a terminal |
| Right, › | the app's actions | | |
| Left, Backspace on an empty field | back from the actions | back to apps | back to apps |
| Tab, Shift+Tab | the next or previous mode | the next or previous mode | the next or previous mode |
| Esc | empty the field; on an empty field close | the same | the same |
| F1, `?` | the keys | F1: the keys | F1: the keys |

- Ctrl+J and Ctrl+K move in the launcher's and the clipboard's search field, so Ctrl+K there no
  longer deletes to the end of the text. Ctrl+Tab and Ctrl+Shift+Tab still go to the next or
  previous panel.
- Shift+Enter on an app (or one of its actions) closes the island, gives the focus back to the
  monitor it came from, focuses an empty workspace there and starts the app on it: on niri the
  empty workspace at the end of that monitor (the last unnamed one); on Hyprland the first
  empty workspace of that monitor (`workspace emptym`; not tried on Hyprland yet). With
  `launcher.shiftEnter: "run"` Shift+Enter in the app search runs the typed text as a command
  instead (the earlier behaviour).
- Esc empties the field; on an empty field it closes the island. In an app's actions it goes back
  to the results first, and with the key help showing it closes the help first.
  `launcher.escape: "close"` closes at once, text or not.
- F1, or `?` on the empty app search, shows the launcher's keys in place of the rows, with what
  each does in the mode the field is in (keys that do nothing there are left out). Any key
  closes it again: a letter or other character typed without Ctrl or Alt closes it and goes
  into the field; any other key (Esc, Delete, the arrows, Alt+P, …) only closes it. Elsewhere `?` is just text.
- The pointer selects the row it moves onto; a list that changes under a pointer that stays
  still keeps the keyboard's selection (the row under the pointer only gets the lighter hover
  fill).
- Right (at the end of the text), or a click on the chevron (›, on the selected or hovered row
  of an app that has actions), lists the app's actions ("New private window"): the app's name
  moves into the field as a back chip and typing filters the actions. Enter runs one; Left at
  the start of the field, Backspace on an empty field, a click on the chip or Esc go back to the
  results as they were (the same text, the same app selected).

The field has three modes, and the glyph at its start says which: a magnifier for apps, `=` for
the calculator, a prompt for commands. The placeholder says what it does: "Search apps",
"Calculate", "Run a command".

- Typing `=` or `$` first (or pasting text that starts with one) switches to the calculator or
  the command mode; the character goes into the glyph, not the text. Backspace on the empty
  field goes back to apps.
- Tab switches the mode, keeping what is typed: apps, calculator, command, then apps again
  (Shift+Tab the other way); a mode turned off (`launcher.calculator`, `launcher.run`) is
  skipped, and then its `=` or `$` is plain text. In an app's actions Tab and Shift+Tab move like
  Down and Up. `launcher.tab: "next"` makes them move everywhere.
- The calculator shows one row with the result, selected: `2*(3+4)` shows 14. Enter (or the
  copy button on the row) copies it, the row lights for a moment and the island closes. The
  built-in knows numbers, `+ - * /`, `^` (power, `-2^2` is -4, `2^3^2` is 512), `%`
  (remainder) and parentheses. [qalc](https://qalculate.github.io/) (part of the package)
  answers the rest (`5 km to mi`, `sqrt(2)`), and the row then says "via qalc"; while qalc
  works the row shows "…" (from 150 ms after the last key). An unfinished calculation shows
  why, in a lighter colour; one qalc can't answer shows "no result". Text with `command`,
  `export`, `load`, `plot`, a quote or a backslash never goes to qalc, as those can run
  commands or touch files. With `launcher.calculator: "auto"` a calculation typed in the app
  search gets the top row, the matching apps follow under "Apps" (qalc only in the calculator
  mode).
- The command mode shows one row with the command: `notify-send hi`, Enter runs it with
  `sh -c` in `$HOME`, its output goes to the journal (`journalctl --user -t myelin-run`, when
  `systemd-cat` is there); Shift+Enter runs it in `launcher.terminal`. On an empty field the
  mode lists the commands run before under "Recent", newest first, the first one selected:
  Enter runs the selected one (Shift+Enter in a terminal), Up/Down move through them. The
  last `launcher.history` (20) commands are kept, each once, also those run with Shift+Enter
  or from the app search (`launcher.shiftEnter: "run"`). A command typed with a leading space
  is run but leaves no trace of its text: not kept for Recent, not in the log, its systemd
  scope named "Command", and if it fails the notification says "Command · exited 1", peeks
  and isn't kept in the history.

An app, an action or a command started from the launcher that ends with an error within its
first 2 seconds brings a low notification (with the notifications module on, see Notifications),
so a typo or a missing program doesn't fail silently: "Blender · couldn't start" for an app, "htop -d 5 · exited 1" for a command (with
its exit status). It peeks like any notification and stays in the history. A program that is
still running after 2 seconds, or that ends without an error, brings nothing; links opened from
notifications aren't watched.

Every launch runs in a systemd scope of its own under `app.slice` (`systemd-run --user
--scope`, unit `app-myelin-<desktop id>-<random>.scope`), so apps outlive a restart or crash of
the shell; links from notifications start the same way. The app gets the environment the shell
was started with, without what the `myelin` launcher adds for the shell itself (Qt plugin and
QML paths, `XDG_DATA_DIRS`, `PATH`, `FONTCONFIG_FILE`, `QS_CONFIG_PATH`). Without `systemd-run` apps start as the
shell's children and end with it (a warning in the log). The log lists every launch's command
line.

Apps that need a terminal (`Terminal=true`, e.g. htop) start in `launcher.terminal`, by default
[xdg-terminal-exec](https://github.com/Vladimir-csp/xdg-terminal-exec) (the NixOS module
installs it), which picks the terminal from `~/.config/xdg-terminals.list` (one desktop id per
line, e.g. `Alacritty.desktop`): create that file if the system doesn't set one. Or name a
terminal and the flag that runs a command in it, e.g. `"launcher": { "terminal": "foot -e" }`; the
app's command line comes after it.

Each app's frecency (a score, the time of that score, its last launch) is kept in
`$XDG_STATE_HOME/myelin/launcher-usage.json` (else `~/.local/state/myelin/`; folder 0700, file
600). A file with plain launch counts from an earlier version is read (each count becomes the
score at the app's last launch) and written in the new form on the next launch. Apps that are
gone and weren't launched for 90 days are dropped from it. A file that isn't valid JSON is never overwritten (a warning says so);
delete it to start over.

The commands for Recent are kept in `launcher-history.json` in the same folder (600), newest
first. With `launcher.history: 0` none are kept and the file is emptied; lowering the number
shortens the file at once. A file that isn't such a list is never overwritten (Recent then
lasts until the shell restarts, and a warning says so).

## Clipboard

`myelin ipc call island open clipboard` (bind it to a key, e.g. Mod+V) opens the clipboard
history: pinned entries first, then the history, newest first. Typing filters it (every word,
any case, accents ignored): pinned and history together, without their labels, the matched
letters lit.

Each row shows what kind of entry it is at its left: a link glyph for a URL or mail address, a
file glyph for a path that exists (a long one is shortened in the middle), a swatch for a
colour (`#rgb`, `#rrggbb`, `#rrggbbaa`, `rgb()`, `oklch()`), a thumbnail for an image (its
format, dimensions and size as the text), the image-off glyph for an image too large to keep
(a muted row "Image too large"); plain text leaves the place empty, so every entry starts at
one edge. The selected row (the first on open, then where the keys move; the pointer
selects nothing) opens: a long text to three lines, an image to a bigger picture with its
format, dimensions and size under it.

The shell keeps the history itself: it runs `wl-paste --watch` with
[cliphist](https://github.com/sentriz/cliphist) (both come with the package). Remove other
cliphist watchers, such as home-manager's `services.cliphist`, or every copy is stored twice
in different places. Your own cliphist config and `CLIPHIST_*` variables don't affect it.
`clipboard.enable: false` leaves the history to another tool: the watcher stops, the panel and its
dock icon go, and the kept entries stay as they are.

- Enter pastes the entry into the window below: the island closes, the entry goes on the
  clipboard and, once the window that had the focus has the keyboard again, `wtype` presses
  Shift+Insert. Shift+Insert pastes the clipboard in most programs, but the PRIMARY selection
  (the last text selected) in many terminals (Alacritty, foot, kitty, wezterm), so before the
  keys the entry goes on the PRIMARY selection as well; what you had selected for a middle
  click is replaced. When PRIMARY can't be set (the log says so, once), the paste presses
  the `"auto"` keys instead, so a terminal never pastes an older selection.
  `clipboard.pasteKeys` sends other keys instead (then PRIMARY is left alone): `"auto"`
  presses Ctrl+V, or Ctrl+Shift+V in a terminal from `clipboard.terminals` (images always
  Ctrl+V). Shift+Enter only copies. `clipboard.onPick: "copy"` swaps the two.
  A click does what Enter does. An image too large to keep takes neither (there is nothing
  to copy).
- With no window to paste into (on niri: the island was opened over an empty workspace),
  Enter only copies: no keys are sent (the log says `no window, copied only`).
- Alt+P pins or unpins; after a pin the selection is on the pinned entry. Delete at the end of
  the search text (nothing selected in it) removes the entry and the selection moves to the
  next one; elsewhere in the text Delete edits it. With the pointer on a row, Pin (or Unpin)
  and × (Remove) show as buttons. Unpinning an entry the history no longer has puts it back
  on top of the history; one over 5 MB (kept by an older version) can't go back and stays
  pinned, and such an entry can't be pinned (the log says why).
- The trash at the end of the search field empties the history: click it twice within 2 s
  (the first click turns it into a red "Clear history?"); pinned entries stay. It is gone
  while the history is empty. With `clipboard.watch` off the field says "Not recording" over
  the entries kept; with none kept the panel says "Clipboard history is off".
- Up/Down move (wrapping round from the last entry to the first and back), so do
  Tab/Shift+Tab, Ctrl+J/Ctrl+K and Ctrl+N/Ctrl+P (stopping at the ends); PageUp/PageDown move
  by a page.
- Esc empties the search field; on an empty field it closes the island. It follows the
  launcher's setting: `launcher.escape: "close"` closes at once, text or not.
- F1, or `?` on the empty search field, shows the clipboard's keys in place of the rows (Enter
  and Shift+Enter as `clipboard.onPick` sets them, Esc as `launcher.escape` does). Any key
  closes it again: a letter or other character typed without Ctrl or Alt closes it and goes
  into the field; any other key (Esc, Delete, the arrows, Alt+P, …) only closes it. Elsewhere `?` is just text.

Like Windows' clipboard history, the history lasts for the session: it lives in
`$XDG_RUNTIME_DIR/myelin/clipboard.db` (in RAM, gone at logout or reboot; a restart of the
shell keeps it). `clipboard.history: "persistent"` keeps it in
`$XDG_STATE_HOME/myelin/clipboard.db` (else `~/.local/state/myelin/`) instead. Pinned entries
are always kept, in `$XDG_STATE_HOME/myelin/clipboard-pinned.db`. Folders are made 0700, the
databases 600.

What is kept:

- At most `clipboard.max` entries (100); the oldest go first. Copying something the history
  already has moves it to the top instead of adding it again. A history longer than
  `clipboard.max` (after lowering it) is cut to it at the next copy, for good.
- Images: png, jpeg, gif, bmp and tiff, at most `clipboard.maxImages` of them and at most
  256 MiB together; the oldest go first.
- An entry is at most 5 MB (5000000 bytes, cliphist's own limit). A bigger image is kept as a
  row "Image too large" instead of its data (Pin and Delete work on it, a pick copies
  nothing); bigger text isn't stored (the log says `too-large`). Reading a copy stops just
  past 5 MB.
- A copy whose data takes longer than 10 s to arrive isn't stored (the log says `timeout`).
- A file manager's copy that offers only a list of files (`text/uri-list`, e.g. Nautilus) is
  kept as that list of `file://` URLs; it pastes as text.

RAM: `$XDG_RUNTIME_DIR` is a tmpfs (by default 10 % of RAM), so the session history takes
memory: up to 256 MiB of images plus the text. Deleting entries or trimming the history doesn't
shrink the database file; clearing the history (the trash) does. Thumbnails are decoded into
`$XDG_RUNTIME_DIR/myelin/clipboard-images/` while the panel is open and deleted when it closes.

Passwords:

- Copies a password manager marks as secret (an offer with the type
  `x-kde-passwordManagerHint`, whatever its value, e.g. KeePassXC) are never stored.
- A program that clears the clipboard after a while (it sets empty text, or a single NUL
  character as Bitwarden does in Chromium) removes its own copy from the history. Only its own:
  the entry is removed only when it is still the newest and was stored by the copy right before
  the clear. A clear after a KeePassXC copy, after a
  copy that wasn't stored, or after a newer copy removes nothing. In Bitwarden, set its
  "Clear clipboard" option for this. A program that clears by just dropping its
  copy (offering nothing) isn't seen; neither is a program that quits (its copy stays).
- Copying a blank line or spaces stores nothing (cliphist skips them) and removes nothing.

Each copy writes a line to the log (`journalctl --user -u myelin | grep clipboard:`): what
happened (`stored`, `skipped`, `cleared`), the clipboard state, the byte count and the type,
never the content.

## Wallpaper

Myelin draws the wallpaper itself, on every monitor (a background layer surface, namespace
`myelin-wallpaper`, that takes no input), so swaybg (or swww, hyprpaper) goes: remove it from
the compositor's startup. `wallpaper.enable: false` leaves the wallpaper to such a tool: it turns
the wallpaper module off, the picker and the `wallpaper` IPC target with it, and nothing rotates
or writes the picks (`wallpaper.json`, below) meanwhile.

`myelin ipc call island open wallpaper` (or the dock's picture icon) opens the picker over the
images in `wallpaper.folder` (`~/Pictures/Wallpapers`; not its subfolders): a strip with the
selected one large in the middle and its neighbours smaller at its sides, every frame in the shape
of the screen it is for (an upright monitor's frames are the landscape ones turned), its name and
number under it. Thumbnails load as they come near the selection. Files added to the folder show
up while the shell runs.

- Left/Right, Up/Down and the mouse wheel move by one, PageUp/PageDown by 5, Home/End to the
  first and last; moving stops at the ends. A click on another image moves there. F1 or `?`
  lists the keys.
- With more than one monitor (and `wallpaper.perScreen`), a screen control above the strip picks
  which one the image is for: "All screens", then each monitor by its model (with the output
  name when two have the same). It starts on "All screens" (`wallpaper.openOn: "island"`: on the
  island's monitor); Tab and Shift+Tab (or a click) go to the next and the previous one,
  selecting that monitor's image.
- Moving sets the image after a short pause: on the chosen monitor; on "All screens" a move sets
  every monitor and drops their own picks. Enter, a click on the middle image, Esc or any other
  close (a click outside, the island closing on its own, another state) closes the island; a
  move still waiting for its pause is set first; without a move nothing is set.
- `wallpaper.confirm: true` sets only on Enter: moving selects, and the desktop shows the
  selected image after the pause (`wallpaper.preview`; `false`: only after Enter). Enter, or a
  click on the middle image, keeps it (on the chosen monitor; "All screens" sets every monitor
  and drops their own picks) and closes the island. Esc, or closing the picker any other way than
  Enter, puts back the image before; going to another monitor ends the preview.

Readable formats: jpg, png, webp, bmp, gif (its first frame), tiff, avif, jxl, heic/heif, svg
(any case in the file name); others aren't listed. A new image fades in over
`wallpaper.transition` ms. `wallpaper.fill` `"cover"` (the default) covers the monitor like
`swaybg -m fill`; images are decoded at the monitor's size, except for `"center"`, which needs the
image's own size. An image that can't be loaded (gone, broken, or a PNG above Qt's 256 MB image
limit) gets a warning in the log; the monitor keeps what it shows, or at start shows
`wallpaper.default`, else only `wallpaper.color`.

The pick is kept in `$XDG_STATE_HOME/myelin/wallpaper.json` (else `~/.local/state/myelin/`;
folder 0700, file 600) and comes back after a restart; the settings file is never written. A
file that isn't valid JSON is never overwritten (a warning says so); picks then last until the
shell exits. To start with the image swaybg showed, set `wallpaper.default` to it, or pick it
once.

IPC (`myelin ipc call wallpaper <fn>`): `set <path>` (any image file, also outside the folder;
`~` works) answers `ok` or what is wrong with the path (not absolute, not a readable format); a
file that then doesn't load gets a warning in the log and changes nothing. `next` and `previous`
go through the folder (from an image outside it: the first or the last), `random` picks another
one, `get` prints the path. `next`, `previous` and `random` wait until the shell has read its file
and the folder; `get` answers at once (empty before that).

- `wallpaper.rotate: "timed"` changes to a random other image every `wallpaper.interval`
  minutes, `"login"` once per login: the first start in a boot (a marker in
  `$XDG_RUNTIME_DIR/myelin/` with the boot id; a restart of the shell, or a new login in the same
  boot with lingering on, keeps the image).
- `wallpaper.perScreen` (on by default) gives each monitor its own image: the picker acts on the
  monitor its screen control names, `set`, `next`, `previous`, `random` and `get` on the island's
  monitor, `setOutput <path> <output>` on any (by output name, e.g. `DP-1`); a monitor without
  its own shows the shared one. Rotation gives every monitor its own random image. `false` sets every monitor at once: every monitor
  shows the shared one; the monitors' own picks are kept for next time.
- A `wallpaper.folder` that doesn't exist when the shell starts (or when the setting changes)
  lists nothing; created later, it shows up after a restart of the shell.

niri's overview shows the workspaces over its own backdrop colour. To see the wallpaper there
too, put it into the backdrop and make the workspaces' background transparent (both are needed:
the first alone hides the wallpaper behind the workspaces). The wallpaper then stays still while
switching workspaces:

```kdl
layer-rule {
    match namespace="^myelin-wallpaper$"
    place-within-backdrop true
}

layout {
    background-color "transparent"
}
```

## Brightness

The display view (a monitor in the dock, before the wallpaper) has a brightness slider per display:
the laptop's panel and every external monitor that answers DDC/CI. The display the island is on comes
first, its name under it only when there is more than one display ("DELL U2720Q · this screen")
or when it is on another screen ("Built-in · eDP-1"); the others follow under "Other displays", in
the order of the outputs, each named with its output ("LG HDR 4K · DP-2"). Then the keyboard light,
when there is one: as steps while it has at most 4 levels above off (Off
and On; Off, Low, High; Off, Low, Medium, High; from four levels Off, 1, 2, …), else as a slider;
without a display it is the first row. With nothing to adjust the view says so and the dock has no
monitor icon (a keybind or `myelin ipc call island open display` still opens it). The Linked chip
on "Other displays" makes every display move
with the first one, each keeping its offset (one held at 0 or 100 % gets it back on the way back);
moving another display alone turns it off, and it stays as it is until myelin restarts. A monitor
plugged in or out fades its row in or out. In the open view Up and Down move between the rows (and
the chip), Left and Right step the focused row by `display.step` (the first row while none has the
focus); the wheel on a slider steps the same. The brightness keys call myelin, which sets the level
and peeks it (replacing `brightnessctl` binds); a click on that peek opens the display view. All of
it is the display module (`display.enable`): with it off the view, its icon and the `brightness`
IPC target are gone. niri:

```kdl
binds {
    XF86MonBrightnessUp allow-when-locked=true { spawn "myelin" "ipc" "call" "brightness" "up"; }
    XF86MonBrightnessDown allow-when-locked=true { spawn "myelin" "ipc" "call" "brightness" "down"; }
    XF86KbdBrightnessUp allow-when-locked=true { spawn "myelin" "ipc" "call" "brightness" "kbdUp"; }
    XF86KbdBrightnessDown allow-when-locked=true { spawn "myelin" "ipc" "call" "brightness" "kbdDown"; }
}
```

Hyprland (`bindel`: repeats while held, works while locked):

```ini
bindel = , XF86MonBrightnessUp, exec, myelin ipc call brightness up
bindel = , XF86MonBrightnessDown, exec, myelin ipc call brightness down
bindel = , XF86KbdBrightnessUp, exec, myelin ipc call brightness kbdUp
bindel = , XF86KbdBrightnessDown, exec, myelin ipc call brightness kbdDown
```

IPC (`myelin ipc call brightness <fn>`): `up` and `down` step by `display.step` percent, `set
<percent>` sets a level; they change the display on the focused output (every display when that
output has none), or with `display.keys: "all"` every display. With Linked on, the display on
the focused output (else the first) moves and the others follow it. `kbdUp` and `kbdDown` step the
keyboard light (one step when it has at most 10, else `display.step` percent). `get` prints
each display's level and the keyboard light's (`Keyboard N%`).

- The laptop's panel: one backlight from `/sys/class/backlight` (firmware before platform before
  raw), set through logind (the system's `busctl`), so no udev rule or group is needed; this works
  only while your session is the one in the foreground. Its levels follow a curve like
  `brightnessctl -e` (`display.exponent` 4: finer steps when dark; 1: linear). It never goes below
  `display.min` percent (through the curve) nor below one raw step, so it never goes black; with
  the curve that lowest step can read a few percent.
- External monitors: DDC/CI through ddcutil (see Dependencies), linear (a monitor's own
  scale). They need read and write access to `/dev/i2c-*`: on NixOS `hardware.i2c.enable = true`,
  which the module sets (`nixos-rebuild switch` loads the `i2c-dev` module; if the slider is
  still missing after a switch, reboot); without it the log says so once and
  monitors get no slider. A monitor whose DDC/CI is off in its menu, or one that doesn't answer,
  gets none either. DDC is slow (a tenth of a second or more per change): the slider follows the
  pointer at once, the change is sent 250 ms after it stops, and the value reads "…" until the
  monitor took it. A monitor plugged in shows up about 2 s later (one more
  look after 10 s). The `ddcci` kernel driver (ddcci-driver-linux) holds the monitors' DDC
  address: ddcutil then sees them busy, and myelin skips that driver's backlights; use one or the
  other. `display.ddc: false` leaves monitors alone.
- Changes made elsewhere (another tool, a firmware key) move the sliders but don't peek: the
  panel's and the keyboard light's files are watched and read every second,
  monitors are read again when the display view opens.

## Lock

The shell is the session's lock screen (ext-session-lock; it replaces swaylock): every monitor shows
the theme's ground colour (`lock.background: "wallpaper"`: the wallpaper, dimmed, while the wallpaper
module is on), and the island's monitor the face, laid out like GNOME's login screen
(`lock.input: "field"`): at rest the clock and the date; any key (it is already typed) or a click
brings up the prompt: the clock moves up, your picture (AccountsService's, else `~/.face`, else
your initial) and name (from `/etc/passwd`), and the password field, a bullet per character. After
30 s without a key it rests again. Type on any monitor (niri gives the keyboard to the lock surface
under the cursor); dead keys and compose work. Enter checks the password (the field dims,
"Checking…"); a wrong one shakes the field ("Wrong password"); Escape clears what was typed and
gives up a check that is still running. Caps Lock shows a glyph in the field and "Caps Lock is on"
under it; with more than one keyboard layout the field shows the current one, and Tab switches.
Text from PAM (e.g. a locked account) shows under the field, before anything else. An accepted
password fills the field with the accent for 150 ms, then the lock ends and what it showed fades
out in 200 ms; the island is at rest (the lock closes whatever was open). `lock.input: "ring"` keeps
swaylock's ring (a lock glyph in it): each key lights a piece of it (in the accent colour, a
removed one in red), and the words go under it. Every size is in font units, so `fonts.size` and
`island.scale` scale the lock screen too.

What locks: `myelin ipc call lock lock`, the power view's Lock, `loginctl lock-session` (logind
asks the session's locker), the idle stage (see Idle), and the system going to sleep
(`lock.beforeSleep`: myelin holds a logind sleep delay and lets the sleep go ahead once the lock
is up; logind waits at most `InhibitDelayMaxSec`, 5 s). What unlocks: the password, and logind's
Unlock (`loginctl unlock-session`, `loginctl unlock-sessions`; only you and root can send it;
`lock.logindUnlock: false` ignores it). Nothing else, no IPC: an error, a crash or a refused lock
never unlocks. If the compositor ends the lock on its own (another locker holds the session, a
surface failed), the log says so and myelin tries once more a second later.

niri (`loginctl lock-session` reaches myelin through logind; `myelin ipc call lock lock` works too):

```kdl
binds {
    Super+Alt+L { spawn "loginctl" "lock-session"; }
}
```

Hyprland: `bind = SUPER ALT, L, exec, loginctl lock-session`, and `misc:allow_session_lock_restore
= true` in its config, so a restarted myelin can take over the lock of the one that died.

Remove swaylock and swayidle (and any `before-sleep` hook) in the same switch: while swaylock holds
the lock, the compositor refuses myelin's, and swayidle would lock as well.

The password goes to PAM service `myelin`: the NixOS module makes `/etc/pam.d/myelin` (pam_unix;
fingerprint login stays out even with fprintd's PAM on: `security.pam.services.myelin.fprintAuth`
defaults to `false`). Without that file the package's own `pam/myelin` (pam_unix) is used, and
`lock.pam.directory` / `lock.pam.service` pick another file; one that doesn't exist falls back the
same way, with a warning, never to PAM's `other`. Check the service after the switch, before you
rely on it: `nix run nixpkgs#pamtester -- myelin $USER authenticate`.

Try it in a window first: `nix run .#locktest` starts a nested niri (a window in your session) with
only the lock screen and locks it; the menu in the terminal locks again, hot-reloads the test shell
while locked (the lock has to stay) and kills it with `kill -9` (niri shows its red screen until a
new lock replaces the dead one). The test shell leaves logind alone (no LockedHint, no sleep delay).
`MYELIN_LOCKTEST_XKB=de nix run .#locktest` sets the keyboard layout, e.g. for a dead-key password.

A crash or restart while locked keeps the session locked (niri shows a dark red screen); myelin
locks again when it starts and finds logind's LockedHint set (niri sets it when started with
`niri-session`; myelin sets it too). If you are stuck at the lock screen, from a text console
(Ctrl+Alt+F2, log in as yourself), in this order:

1. `systemctl --user restart myelin`, then go back (Ctrl+Alt+F1 or the console niri runs on) and
   type the password: myelin locks again from LockedHint. If it doesn't lock again (it crashed
   before the lock was complete, so no hint was set: niri stays red), also run
   `myelin ipc --any-display call lock lock` from the console (a console has no display, and
   myelin only answers its own display's calls without that flag), then type the password.
2. If the password is never accepted (PAM broken): `loginctl unlock-sessions` (myelin must be
   running).
3. If `systemctl --user status myelin` says the unit hit its start limit: `systemctl --user
   reset-failed myelin` first, then 1.
4. Last resort: `loginctl terminate-session <id>` (`loginctl list-sessions`): ends the session,
   unsaved work is lost.

## Idle

After a while without input (ext-idle-notify; replaces swayidle), each a time in seconds, 0 = off:
`idle.lock` (900) locks, `idle.monitorsOff` (1200) powers the monitors off (niri's
`power-off-monitors`, Hyprland's `dpms off`; input powers them on again), `idle.suspend` (0)
suspends (`systemctl suspend`), and `idle.dim` (0) dims the screens that many seconds before the
lock stage, fading to `idle.dimOpacity` black over a second; any input lifts it in 150 ms. While
dimmed, a status peek counts down to the lock ("Locking in 20 s", updated in place every second;
with `peek.status` on), and the dim leaves the island out so it stays readable.
Together with `lock.beforeSleep` the defaults do what `swayidle -w timeout 900 'swaylock -f'
timeout 1200 'niri msg action power-off-monitors' before-sleep 'swaylock -f'` did.

Apps that inhibit idle (a playing video, the compositor's `org.freedesktop.ScreenSaver` users)
hold every stage off; with `idle.inhibitWhenPlaying` a playing media player does too, also one
that doesn't inhibit by itself, while the media module is on (`media.enable`). `myelin ipc call
idle keepAwake` holds them off until `allowSleep` (or a restart); `toggle` switches, as does the
power panel's Awake tile (lit while on). While locked only the lock screen is shown, so apps'
inhibitors stop counting: the monitors still go off.

## Colours from GNOME

With `theme.source` `"gnome"` (the default) the island takes libadwaita's colours (1.10) and
follows two of GNOME's settings live, as GNOME's own apps do: `color-scheme` (the light or dark
style) and `accent-color`, both in `org.gnome.desktop.interface`. GNOME Settings' Appearance page
changes them, and so does `gsettings set org.gnome.desktop.interface accent-color purple` or
`dconf write /org/gnome/desktop/interface/color-scheme "'prefer-dark'"`.

- `color-scheme` `"prefer-dark"`, or unset (a system that never ran GNOME): the dark style;
  `"default"` or `"prefer-light"`: the light one. `theme.mode` `"dark"` or `"light"` sets the
  style whatever GNOME says.
- `accent-color`: blue, teal, green, yellow, orange, red, pink, purple or slate; unset or unknown:
  blue.
- The accent fills switches, sliders, progress bars, primary buttons, badges and the active
  workspace; text, icons, lines and dots in the accent colour take the lighter (dark style) or
  darker (light style) variant libadwaita makes for them, which stays readable. The status
  colours (charging, a warning, something failed) are made the same way from libadwaita's.

The shell reads both keys with `dconf read` when it starts (or when `theme.source` turns to
`"gnome"`) and runs `dconf watch` while that source is on (dconf: see Dependencies). No GNOME
session is needed: `dconf read` reads the user's settings database itself, and changes reach `dconf
watch` over the session bus from dconf's own service, which D-Bus starts when something writes
(on NixOS `programs.dconf.enable`; GNOME, Plasma and other desktops turn it on). Without that
service nothing can change the keys, and the shell keeps what it read. A `dconf watch` that ends
is restarted every 10 s.

## VPN

The VPN module (`vpn.enable`, off by default) shows the user's VPN connections in a panel with a
dock icon in the connect section, green while one is connected (muted otherwise, never red). Its
sources:

- **NetworkManager's VPN and WireGuard profiles** (`nmcli`): each profile a row with its kind,
  Connect and Disconnect under the pointer (the header's switch when there is only one profile).
  `nmcli monitor` says when they change (with a poll every 60 s, 30 s while the panel shows). A
  profile whose password NetworkManager has no agent for (no nm-applet or desktop agent running)
  opens a password field under its row; what is typed goes to `nmcli` on stdin as a passwd-file
  and is kept nowhere; a refused one says "Wrong password?". Single sign-on and one-time codes
  (OpenConnect) need an interactive login: use nm-applet or the desktop's own dialog.
- **Tailscale** (`tailscale`, talking to the system's tailscaled): the switch runs a bare
  `tailscale up` or `down`, the list picks the exit node (`tailscale set --exit-node`), grouped by
  `vpn.exitNodes`; `tailscale debug watch-ipn` says when the state changes. Changing Tailscale
  needs root or the operator role: once, `sudo tailscale set --operator=$USER` (the panel shows
  that line when it is refused). Logged out, Log in runs `tailscale up` and opens the login page
  it gives in the browser (`xdg-open`; the link isn't logged). When the user's own settings need
  flags on `tailscale up` (an advertised route, a custom login server), the panel can't log in or
  turn it on and says "Run tailscale up in a terminal".
- **A command of the user's** (`vpn.command.*`, for any VPN with a command line: Mullvad,
  ProtonVPN, wg-quick units, a script): `vpn.command.status` prints the state as waybar's
  custom-module JSON, one line per run (every `vpn.command.interval` seconds) or per change (0),
  optionally with the current `server`, a `location`, the `servers` to pick from (with latency) and
  `killSwitch`; `vpn.command.up`, `down` and `killSwitch` change it. Picking a server runs `up`
  with `{server}` filled in. A status line that isn't JSON, a failure or a time-out keeps the last
  good state and says "No status".

`vpn.sources` names the sources and their order; empty (the default), each source found shows
(NetworkManager when it has a VPN profile, Tailscale when it answers; one not found is looked for
again when the panel opens, at most every 30 s).
One source fills the panel (its switch in the header, its kill switch, its list); several each get
a section with their own switch. With none the panel says what it looks for.

Every command but the watchers (`nmcli monitor`, `tailscale debug watch-ipn`) and a continuous
status runs under coreutils' `timeout` (10 s for a status or a list, 30 s for an action, 40 s for
nmcli's, which waits 30 s itself, 45 s for `tailscale up` and `down`, 120 s for a login). Every
command's output is kept out of the log: the log says only which command failed and its exit
code. Commands show in the process list with their arguments, so a command reads its own secrets
(a file, a keyring) instead of taking them as arguments. Nothing runs while the module is off.

## Server

The Server module (`server.enable`, off by default) shows the user's servers in a panel with a dock
icon in the connect section, red while a server is down or can't be read (a stopped service doesn't
redden it). Each server shows its name, a line of numbers (`server.metrics`: "Up 14d · CPU 22% ·
Disk 61%"), its state on the right and its services, each with a dot and running, stopped,
pending, maintenance or unknown. `server.sources` lists where they come from:

- **local** (the default): this machine, under its host name: CPU, memory, uptime and load from
  /proc, the disk from `df`, and the systemd `units` given (`is-active`) as services.
- **prometheus**: instant queries against a Prometheus server for a node_exporter target (picked
  by `selector`), plus a query per service.
- **node**: a node_exporter's `/metrics` itself.
- **glances**: a Glances web server's API (version 4 or 5). Not tested against a live server.
- **kuma**: an Uptime Kuma status page: its monitors as services (give it the same `name` as the
  server's other source). Not tested against a live server.
- **command**: a program of the user's printing a JSON line with the numbers and services (see
  `server.sources`), for anything the other kinds don't reach (an SSH call, an API with its own
  login).

Sources with the same `name` add up to one server. Each source is read every `interval` seconds
while the panel shows and every `server.background` seconds while it doesn't; a failed read keeps
the last numbers, dimmed, with the state and a note. Every command runs under coreutils' `timeout`
(5 s for `df` and `systemctl`, 20 s for a status command), every request gives up after the
source's interval (10 s at most); what a command prints and what a server answers are never
logged. A login for the HTTP kinds (Prometheus, node_exporter behind a proxy, Glances, Uptime
Kuma) lives in a file the settings name
(`passwordFile` with `user`, or `tokenFile`), read at each request; such a source needs an https
URL (or a loopback one), and when an answer comes from another host than the one set (a redirect,
which would carry the login along) the source stops asking until its settings change.

## Settings

Settings files, all optional, each reloaded on change. Layers, later ones win:

1. the built-in defaults (below);
2. the system files: `myelin/settings.json` in each folder of `$XDG_CONFIG_DIRS` (the first folder
   listed wins), else `/etc/xdg/myelin/settings.json`, which the NixOS module writes;
3. the user's file, `$XDG_CONFIG_HOME/myelin/settings.json` (else `~/.config/myelin/settings.json`),
   hand-written or by home-manager;
4. the settings page's changes, `$XDG_STATE_HOME/myelin/overrides.json` (else
   `~/.local/state/myelin/overrides.json`): a settings object like the files, holding only the keys
   the page changed. The page never writes the settings files.

A file sets only the keys it wants; every other key keeps the value of the layers below. Objects
merge key by key, other values (lists too) replace. A value of the wrong type, a colour Qt can't read,
a value outside the allowed ones (below) or an unknown key gets a warning in the log naming its file,
and the value of the layers below; a file that isn't valid JSON (or not an object) gets a warning and
keeps its last good settings, the other files still apply. A deleted file drops out. A name in a
list of views or bar parts (`dock.sections`, `bar.left`, `bar.center`, `bar.right`) that no view or part has is left out of the list with a warning, once per
name; the list keeps its other names. A removed module's own keys are unknown keys: remove them
too. From Nix, the build checks the files first (see Run).

The page (and `myelin ipc call settings set`) checks each value as the files' would be, applies it
at once and writes overrides.json 300 ms after the last change: pretty-printed, keys in the order
they were set, the state folder made 0700 first. A value equal to what the files give takes the key
out instead, so the file holds only what differs. A broken overrides.json (not JSON, not an
object, not readable) is never written over: changes are refused, naming why, until it is fixed or
deleted. A write that fails keeps the change
until the shell restarts. overrides.json is checked like the files (its problems are warned with its
path, and the value of the files is used). `settings.overrides: false` in a settings file ignores it
as a whole, with one warning: what the files declare is what runs. The `settings.*` keys are read
from the settings files only: overrides.json can't set them (each is ignored with a warning). When
the shell starts, a log line names the keys overrides.json sets that a settings file sets too, since
the page's value wins. `myelin ipc call settings reload` re-reads it with the files.

Each module brings its own keys (its manifest's `settings`: every key with its default, the values
it takes and its description, in one place), under the first words its manifest names
(`ModuleSpec.prefixes`, its name by default) and `bar.<its bar part>.*`; no core key and no other
module has those. Every module has `<name>.enable`, on unless the module declares that key itself
with another default (`vpn` and `server` are off). A
module key that breaks these rules is left out, with a warning at start (from Nix, the build
fails).

A settings file's folder has to exist when the shell starts for changes to load on their own;
otherwise restart the shell or run `myelin ipc call settings reload`, which re-reads every file. The
same command picks up a settings file that was replaced as a symlink (home-manager does; its module
runs the command itself). A file replaced by a rename (an editor's save, the NixOS module's
`/etc` file) is seen on its own.

The bar has three zones, `bar.left`, `bar.center` (in the middle of the bar) and `bar.right`, each
a list of parts in the order shown: `workspaces` (the dots), `clock`, `layout` (the keyboard
layout's short name, `bar.layout`), `battery` (`bar.battery`) and the modules' parts: the tray
module's `tray`. A 1 x 14 divider parts the battery from its neighbours in a zone. The bar is at
most 60 % of the output wide: before the tray would pass that, or pass `bar.tray.max` icons, its
last icons fold into a `+n` chip (an accent dot on it when one of them asks for attention); a click on `+n` opens the tray list, a row per folded
item (a click closes the island and activates it, a middle click closes and secondary-activates,
a right click or the row's menu button opens its menu). Only the first `tray` part folds, and only
the tray: other parts too wide for the limit still widen the bar. While an app records from a
microphone the first `tray` part shows a mic glyph before its icons, also with no tray items
(`sound.mic`, with the sound module): it takes one icon's room, so the icons fold one earlier.
Without a `tray` part on the bar the tray list shows every item. The tray is a module
(`tray.enable`): off, its part, its list, its IPC target and the mic glyph are gone, and off at
start the shell never registers with the session's tray, so another bar's tray can take it (turned
off at run time, only once the shell restarts). Rest, the bar and peeks can always open; a module's
panels (the tray list too) have their module's switch, `<module>.enable`.

The defaults:

<!-- keys: defaults -->
```json
{
  "palette": {
    "background": "#0c0c12", "surface": "#1c1e27", "selection": "#323947", "muted": "#3f4757",
    "text": "#a5b6cf", "textBright": "#e6e8ee", "accent": "#8aa2ff", "urgent": "#ff6b7a",
    "green": "#95d3af", "yellow": "#f1d8a5", "magenta": "#c79bf0", "cyan": "#98d3ee"
  },
  "fonts": { "ui": "Adwaita Sans", "mono": "Adwaita Mono", "size": 12 },
  "theme": { "source": "gnome", "mode": "auto", "labels": "heading" },
  "island": {
    "output": "", "hover": { "open": true, "delay": 120, "leave": 350 }, "closeDelay": 3000,
    "separator": "hairline", "shadow": true, "opacity": 0.97, "radius": 1, "scale": 1.15,
    "motion": "full", "speed": 1, "fullscreen": { "hide": true }
  },
  "peek": {
    "hold": { "level": 1200, "status": 1500 }, "level": true, "status": true, "notifications": true,
    "fullscreen": "quiet", "fullscreenWait": 300, "whileOpen": "history", "collapse": 3,
    "click": "action"
  },
  "bar": {
    "left": ["workspaces"], "center": ["clock"], "right": ["layout", "tray", "battery"],
    "synth": true, "caption": true, "battery": "auto", "layout": "auto",
    "tray": { "tint": "accent", "max": 6 }
  },
  "workspaces": { "empty": true },
  "clock": { "time": "HH:mm", "date": "ddd d MMM", "bar": "{time} · {date}" },
  "dock": { "sections": [], "badges": true, "media": "always" }, "battery": { "low": 15 },
  "lock": {
    "background": "color", "input": "field", "clock": true, "beforeSleep": true,
    "logindUnlock": true, "pam": { "directory": "", "service": "myelin" }
  },
  "idle": {
    "lock": 900, "monitorsOff": 1200, "dim": 0, "dimOpacity": 0.6, "suspend": 0,
    "inhibitWhenPlaying": false
  },
  "settings": { "enable": true, "overrides": true },
  "clipboard": {
    "enable": true, "watch": true, "history": "session", "max": 100, "images": true,
    "maxImages": 50, "onPick": "paste", "pasteKeys": "shift-insert",
    "terminals": [
      "Alacritty", "kitty", "foot", "footclient", "org.wezfurlong.wezterm", "com.mitchellh.ghostty",
      "org.gnome.Console", "org.gnome.Ptyxis", "org.kde.konsole", "konsole", "xterm", "st",
      "st-256color", "com.raggesilver.BlackBox", "rio"
    ],
    "pasteDelay": 100
  },
  "display": { "enable": true, "step": 5, "min": 1, "ddc": true, "keys": "focused", "exponent": 4 },
  "launcher": {
    "enable": true, "terminal": "xdg-terminal-exec", "calculator": "prefix", "qalc": true,
    "run": true, "tab": "mode", "rows": 8, "frecency": 14, "history": 20, "shiftEnter": "workspace",
    "escape": "clear"
  },
  "media": { "enable": true, "players": 3, "ignore": [] },
  "network": { "enable": true, "rows": 3.5, "rowsFixed": true },
  "bluetooth": { "enable": true, "agent": true },
  "notifications": {
    "enable": true, "popups": "queue", "respectAppTimeout": true,
    "timeout": { "low": 2500, "normal": 5000 }, "stickyNormal": "cap", "repeekOnUpdate": "summary",
    "dedupeWindow": 3000,
    "clickOpens": [{ "app": "niri", "summary": "Screenshot captured", "open": "clipboard" }],
    "dnd": { "allowCritical": true, "duration": 0, "steps": [60, 180], "morning": "" },
    "history": {
      "keep": "dismissed", "persist": true, "max": 200, "maxAgeDays": 7, "group": true,
      "criticalFirst": false, "click": "select"
    }
  },
  "power": {
    "enable": true, "actions": ["awake", "lock", "sleep", "restart", "shutdown", "logout"],
    "confirm": "hold"
  },
  "server": {
    "enable": false, "sources": [{ "kind": "local" }], "metrics": ["uptime", "cpu", "disk"],
    "background": 60
  },
  "sound": { "enable": true, "step": 5, "max": 100, "mic": true },
  "tray": { "enable": true, "hide": [] },
  "vpn": {
    "enable": false, "sources": [], "rows": 6, "exitNodes": "city",
    "command": {
      "name": "VPN", "status": [], "interval": 5, "up": [], "down": [], "killSwitch": []
    }
  },
  "wallpaper": {
    "enable": true, "folder": "~/Pictures/Wallpapers", "default": "", "fill": "cover",
    "color": "#000000", "transition": 400, "confirm": false, "preview": true, "openOn": "all",
    "rotate": "off", "interval": 30, "perScreen": true
  }
}
```
<!-- keys: end -->

The defaults are a GNOME look: libadwaita's colours in GNOME's light or dark style with GNOME's
accent colour, followed live (see "Colours from GNOME"), Adwaita Sans, sentence-case bold headings,
a hairline between bar and dock, Adwaita's shadow, everything 1.15 times the design's size
(Adwaita's 39 px rows and 14 px text). The classic look (a monospace font, the palette's colours
with a softer shadow, small upper-case labels, a groove between bar and dock, the design's size)
is these values:

```json
{
  "fonts": { "ui": "JetBrains Mono" },
  "theme": { "source": "palette", "labels": "caps" },
  "island": { "separator": "groove", "scale": 1 }
}
```

JetBrains Mono doesn't come with myelin: any installed monospace font does.

### The settings page

The gear in the dock, between the bell and power, or `myelin ipc call island open settings` opens
the Settings panel (`settings.enable`; a customised `dock.sections` shows the gear only where it
names `settings`). It shows every key but the advanced ones with the
value in effect, in groups: Island, Bar, Dock, Peeks, Look, one per module (titled and ordered as
its panel in the dock, its `<module>.enable` first), Settings, Lock and idle; each with the count
of its rows and, while overrides.json changes some of them, "n changed". Enter, Right or a click
opens a group; the back chip, Left at the start of the field, Backspace on the empty field or Esc
on it go back. Typing searches the open group, or at the root every group ("Group · Label" rows,
Right opens the row's group): each word of the query in the label, the key path or the group's
title, any case, accents ignored.

A row has its label, its key path under it and a control: a switch, a segmented control (one of a
few values), a stepper (by the key's step, within its range, with its unit; held, it repeats) or a
text field (Enter or leaving it sets the text, Esc puts it back; a text the key doesn't take shows
why under the label and changes nothing; a colour has its swatch). A list, a map and the palette
show a summary and Open file, which opens the user's settings.json with `xdg-open` (while it is
there and writable; otherwise a copy button). A change applies at once and goes to overrides.json
(written when the page closes at the latest): a changed row has a dot before its label and Reset,
back to the files' value. A value a file got wrong shows a warn line in place of the key path,
"300 in settings.json is above 150; using the default 100". Enter on a row flips its switch, takes
the next choice, edits its text or opens the file; Ctrl+Left and Ctrl+Right step a number or a
choice; Ctrl+R resets the row; F1 (or `?` on the empty field) shows the keys.

The page is read-only when `settings.overrides` is false, when overrides.json can't be used (not
valid JSON, not a settings object, not readable), or when the user's settings.json exists and isn't
writable (a home-manager link into the Nix store; checked each time the page opens): a lock line
says which, values show as text, and the copy button on the row under the pointer (or Ctrl+C on
the selected one) puts the row on the clipboard as JSON, `{"sound":{"max":150}}`, to paste into
the declared config. What overrides.json holds keeps its dot and Reset, also while
`settings.overrides` is false (ignored, but Reset still takes it out of the file). While
overrides.json can't be used, Reset is hidden and every change is refused with the reason: nothing
writes over that file. The `settings.*` keys always show as text: only the files set them. A NixOS
system file alone keeps the page writable.

### Keys

What each key does, by its first word. This list and the defaults above are generated from the
keys themselves (each key's default and description, in `shell/registry/CoreSettings.qml` and the
modules' manifests; each key also needs a `label`, its name on the settings page) by
`nix/settings-check/docs.py`: change a key there, then run
`nix run .#update-settings-docs` (or `python3 nix/settings-check/docs.py` with quickshell on
`PATH`); the flake check `settings-docs-current` fails while this list is behind.

#### palette

The colours the shell's colour roles are made from with `theme.source` `"palette"` (see "Colour
roles" under Develop); the views use only the roles. A user's `palette.*` applies only with
`theme.source` `"palette"`: the default, `"gnome"`, takes libadwaita's colours and GNOME's accent
instead. Colours (these and `wallpaper.color`) take anything Qt reads as a colour (`#rrggbb`,
`#aarrggbb`, names like `red`).

<!-- keys: palette -->
- `palette.background`: panels, the rest and side notches, text on an accent fill, the lock screen.
- `palette.surface`: the bar, peeks and dock, the inside of the lock screen's ring.
- `palette.selection`: row highlight and hover.
- `palette.muted`: borders, the lock screen's ring.
- `palette.text`: secondary text and icons, hints (at 70 %).
- `palette.textBright`: main text; buttons, tracks, separators and idle dots as see-through
  overlays.
- `palette.accent`: accent.
- `palette.urgent`: something down or failed.
- `palette.green`: success, charging.
- `palette.yellow`: warnings.
- `palette.magenta`: not used by the shell yet.
- `palette.cyan`: not used by the shell yet.
<!-- keys: end -->

#### fonts

<!-- keys: fonts -->
- `fonts.ui`: the island's font, for all its text but code, commands and keys.
- `fonts.mono`: the font of code, commands and keys: the launcher's command and calculator rows, key
  hints.
- `fonts.size`: the island's font size in px (whole, 8 to 24) before `island.scale`, also its unit:
  everything that holds text grows with it (the bar's and rows' heights, dock items, panel widths,
  peeks); secondary text is 1 px smaller, small labels and key hints 2 px (then both scaled), and so
  does the lock screen. The side notches keep their own sizes.
<!-- keys: end -->

Adwaita Sans and Adwaita Mono come with myelin: the `myelin` launcher sets `FONTCONFIG_FILE` to a
fontconfig file of its own (`share/myelin/fonts.conf`) that includes the system's
(`/etc/fonts/fonts.conf`, with the user's fonts and settings) and adds them, so they are there for
the shell only (an install from source without `MYELIN_FONTS_DIR` bundles none: the system's
Adwaita fonts are used, see Install). A session that sets its
own `FONTCONFIG_FILE` loses it inside the shell; apps the launcher starts get it back.

#### theme

<!-- keys: theme -->
- `theme.source`: where the colour set comes from: `"gnome"` (libadwaita's colours in GNOME's light
  or dark style with GNOME's accent colour, followed live, see "Colours from GNOME"; Adwaita's
  popover shadow, darker, with a 1 px dark outline) or `"palette"` (the `palette.*` keys; the
  classic shadow, softer, without the outline).
- `theme.mode`: `"auto"` (GNOME's `color-scheme`), `"dark"` or `"light"`: GNOME's light or dark
  style whatever GNOME says. With `"palette"` it has no effect (the palette's own colours) and a
  value other than `"auto"` gets a warning.
- `theme.labels`: section labels (Apps, Pinned, Other displays, ...): `"heading"`, a bold heading in
  sentence case at the text size, or `"caps"`, small, upper case and letter-spaced in the muted text
  colour.
<!-- keys: end -->

#### island

<!-- keys: island -->
- `island.output`: the monitor that carries the island, by output name (e.g. `DP-1`) or a part of
  the model name. Empty: the largest monitor.
- `island.hover.open`: the pointer at the top edge opens the bar; `false`: it can't (keybinds, IPC
  and peeks only).
- `island.hover.delay`: ms the pointer rests on the notch before the bar opens (a whole number, 0 or
  more).
- `island.hover.leave`: ms after the pointer left a hover-opened bar until it closes (a whole
  number, 0 or more).
- `island.closeDelay`: ms after the pointer left a pinned state until it closes; `0`: a pinned state
  never closes on leave (Escape, a click outside or its action done close it).
- `island.separator`: the line between the bar and the dock: `"hairline"` (one faded line),
  `"groove"` (a dark line over a light one) or `"auto"` (the groove on a dark surface, the hairline
  on a light one).
- `island.shadow`: the drop shadow under the island (its look follows `theme.source`); `false`:
  none.
- `island.opacity`: how opaque the bar, the dock and peeks are, 0.8 to 1; panels are 0.01 less.
- `island.radius`: multiplies every corner radius of the island, 0 to 1.5; 0 is square.
- `island.scale`: multiplies every size of the island, 0.8 to 1.5, on top of the output's own scale:
  heights, widths, gaps, icons, radii, the shadow and the font size (`fonts.size` 12 at 1.15 is 14
  px text). `1` is the design's size. The limits that are parts of the output (the bar's 60 % of its
  width, a panel's 55 % of its height, a peek's 40 %) stay as they are, and so do the side monitors'
  notch and the rest notch (apart from its edge fillets, which peeks share). The lock screen scales
  with it too (its sizes are font units).
- `island.motion`: how the island moves. `"full"`: the shape morphs (open 200 ms, close 150 ms,
  panel to panel 180 ms, peeks 180 ms in) and content fades in during the morph, rising 4 px or
  sliding 12 px (times `island.scale`) towards the new dock icon; `"reduced"`: the shape jumps,
  content still fades, nothing rises, slides or pulses, text too long for its room (the media title)
  doesn't scroll, and the bar has no synth; `"off"`: nothing animates, states switch in one frame
  (no synth or scrolling either).
- `island.speed`: divides every duration of the island's motion, 0.5 to 2: `2` is twice as fast,
  `0.5` half as fast (the design calls it a multiplier; a speed that slows down when raised reads
  backwards).
- `island.fullscreen.hide`: a fullscreen window hides the rest notch on its monitor (and a side
  monitor's notch).
<!-- keys: end -->

#### peek

<!-- keys: peek -->
- `peek.hold.level`: ms a volume, brightness or keyboard light peek stays after the last key; 0:
  until clicked or dismissed. A notification's peek takes its time from `notifications.timeout`.
- `peek.hold.status`: ms a status peek (output or keyboard layout switched) stays; 0: until clicked
  or dismissed. The idle countdown stays until the dim lifts, whatever this is.
- `peek.level`: volume, brightness and keyboard light keys peek.
- `peek.status`: the default output switching to another device and the keyboard layout switching
  peek, and the idle dim counts down to the lock in a peek (see Peeks).
- `peek.notifications`: notifications peek; `false`: they only go to the history (critical ones
  still peek).
- `peek.fullscreen`: what peeks while a fullscreen window covers the island's monitor: `"quiet"`
  (keys, critical notifications and pairing requests), `"all"` (also the other notifications but low
  ones, and status changes) or `"none"`. The notifications held back wait (see
  `peek.fullscreenWait`), a pairing request until the window is gone; keys and status changes held
  back are dropped.
- `peek.fullscreenWait`: s; a notification held back by a fullscreen window peeks once the window is
  gone only if it came within this long, else it stays in the history only. `0`: none peeks
  afterwards.
- `peek.whileOpen`: a notification that comes while the bar or a panel is open: `"history"` (it goes
  to the history; critical ones still peek after) or `"after"` (it peeks once the island is back at
  rest).
- `peek.collapse`: more non-critical notifications waiting than this collapse into one summary peek
  ("4 new · Signal, Thunderbird"); `0`: never.
- `peek.click`: a click on a notification peek: `"action"` runs its default action (else its first;
  without actions it opens what `notifications.clickOpens` names), `"panel"` opens that state (the
  notifications view unless a rule names another).
<!-- keys: end -->

#### bar

<!-- keys: bar -->
- `bar.left`: the parts in the bar's left zone, in order: `workspaces`, `clock`, `layout`,
  `battery`, and the parts modules bring (one takes no room while its module is off). A list may be
  empty and may name a part twice; an unknown name is left out.
- `bar.center`: the parts in the bar's centre zone (in the middle of the bar), in order; the same
  parts and rules as `bar.left`.
- `bar.right`: the parts in the bar's right zone, in order; the same parts and rules as `bar.left`.
- `bar.synth`: the synth, columns of up to four dots rising from the bar's bottom edge across its
  free space, following the spectrum of what plays (cava, at most 30 frames a second). The left
  channel sits left of the centre and the right one right of it, each with its low end next to the
  centre; a soft mask fades the dots out before every zone and the clock (or the caption while one
  shows), following their widths as they change. Drawn only while audio plays: it fades in over 400
  ms when sound starts and out over 1200 ms once its levels fall silent; only with `island.motion`
  `"full"`. `false` hides it and cava doesn't run.
- `bar.caption`: the caption slot: hovering a dock icon, a workspace dot, the clock, the keyboard
  layout, the battery, the mic glyph, a tray item, `+n` or a media title cut short names it in the
  bar's centre in place of the clock (with full `island.motion` the two cross-fade); `false` keeps
  the clock.
- `bar.battery`: `"auto"`: the battery only on a laptop; `"always"`: also another power source
  UPower reports (a UPS on a desktop), hidden only when there is none; `"off"`: never. The power
  panel's battery line shows the same battery, also with `"off"`.
- `bar.layout`: the keyboard layout's short name (`EN`, from xkeyboard-config's indicator for the
  layout niri names; Hyprland's layout code, `US`): `"auto"`: only with more than one layout;
  `"off"`: never.
<!-- keys: end -->

#### workspaces

<!-- keys: workspaces -->
- `workspaces.empty`: dots (on the bar, the rest notch and the side strips) also for workspaces
  without a window; `false`: only the ones with windows, and the active one.
<!-- keys: end -->

#### clock

<!-- keys: clock -->
- `clock.time`: a Qt date format for the time (as `Qt.formatDateTime` takes it, not empty), for the
  bar and the lock screen, e.g. `"h:mm AP"`; text in single quotes stays as it is. A format with
  seconds (`s`) makes the clock tick every second.
- `clock.date`: a Qt date format for the date (as `Qt.formatDateTime` takes it, not empty), for the
  bar and under the lock screen's clock with `lock.input` `"ring"`, e.g. `"dddd d MMMM"`; text in
  single quotes stays as it is. A format with seconds (`s`) makes the clock tick every second.
- `clock.bar`: the bar's clock text; `{time}` and `{date}` stand for the two formats above.
<!-- keys: end -->

#### dock

<!-- keys: dock -->
- `dock.sections`: the dock's icons in sections, in order, with a divider between two sections: a
  list of `{ "name": "...", "items": [...] }`. A name is a label only (never shown); items are view
  names (`island views` lists them, the core's views and the modules' panels), each in one section
  at most. A state that is off has no icon whatever this says, and a section left without icons
  drops with its divider. Empty (the default): the registry's groups, each view in its group at its
  `order`: find (`launcher`, `clipboard`), connect (`network`, `vpn`, `server`), listen (`sound`,
  `media`), look (`display`, `wallpaper`), system (`notifications`, `settings`, `power`). An unknown
  name is left out; an unknown key or a name listed twice drops the list to the layers below. The
  design writes the sections as the `dock` object itself (`"dock": { "find": [...] }`); here they
  are a list under `dock.sections`, because a list keeps its order through the settings layers and
  Nix, and `dock` keeps room for other keys.
  ```json
  "dock": { "sections": [
    { "name": "find", "items": ["launcher", "clipboard"] },
    { "name": "listen", "items": ["sound", "media"] },
    { "name": "system", "items": ["power"] }
  ] }
  ```
- `dock.badges`: the count of unseen notifications on the dock's bell (99+ at most); `false` hides
  it.
- `dock.media`: the media icon: `"always"`, or `"auto"`: only while a player exists. The media state
  still opens by keybind or IPC without one, and the open panel keeps its icon.
<!-- keys: end -->

#### battery

<!-- keys: battery -->
- `battery.low`: below this charge in percent (a whole number, 0 to 100) on battery, the bar's
  battery and the power panel's percent turn red, and for a laptop battery a critical notification
  from "Battery" says so once per discharge (again after the charger was plugged in; with the
  notifications module only). Muting the app `Battery` keeps it from peeking.
<!-- keys: end -->

#### lock

<!-- keys: lock -->
- `lock.background`: `"color"` (the theme's ground colour) or `"wallpaper"` (the wallpaper of each
  monitor, dimmed, while the wallpaper module is on, else the ground colour; it loads after the
  first frame).
- `lock.input`: `"field"`: GNOME's login layout: the clock at rest, any key brings up your picture,
  name and the password field. `"ring"`: the classic ring under the clock, with a lock glyph in it.
- `lock.clock`: the clock and date, at rest and above the field or the ring; `false` goes straight
  to the prompt.
- `lock.beforeSleep`: lock before the system sleeps (see Lock).
- `lock.logindUnlock`: logind's Unlock (`loginctl unlock-session(s)`) unlocks.
- `lock.pam.directory`: where the PAM service file is, an absolute path; `""` is `/etc/pam.d`.
- `lock.pam.service`: the PAM service's file name. A missing file falls back to
  `/etc/pam.d/<service>`, then to the package's own `pam/myelin`.
<!-- keys: end -->

#### idle

<!-- keys: idle -->
- `idle.lock`: seconds without input until the screen locks (a whole number; 0: off).
- `idle.monitorsOff`: seconds without input until the monitors go off (a whole number; 0: off).
- `idle.dim`: seconds before `idle.lock` that the screens dim (0: off; needs `idle.lock`).
- `idle.dimOpacity`: how dark the dim gets (0 to 1).
- `idle.suspend`: seconds without input until the system suspends (a whole number; 0: off).
- `idle.inhibitWhenPlaying`: a playing media player holds the idle stages off, while the media
  module is on (`media.enable`).
<!-- keys: end -->

#### settings

<!-- keys: settings -->
- `settings.enable`: the Settings panel and its dock icon. The page's changes (overrides.json) still
  apply while it is off.
- `settings.overrides`: the settings page's changes, kept in `$XDG_STATE_HOME/myelin/overrides.json`
  (else `~/.local/state/myelin/`), apply over the settings files. `false` ignores overrides.json
  (what the files declare is what runs) and makes the page read-only.
<!-- keys: end -->

The modules' keys, by module:

<!-- keys: modules -->
#### clipboard

- `clipboard.enable`: the clipboard history: its watcher and the Clipboard panel with its dock icon.
  `false` stops the watcher (another history tool can take over); the kept entries stay as they are,
  neither read nor changed.
- `clipboard.watch`: the shell stores what is copied (see Clipboard); `false` stores nothing new,
  the panel still shows what is kept.
- `clipboard.history`: `"session"` (until logout, in RAM) or `"persistent"` (on disk, across
  reboots). Pinned entries persist either way.
- `clipboard.max`: most history entries (at least 1); the oldest go first. A longer history is cut
  to it at the next copy, for good.
- `clipboard.images`: store copied images (png, jpeg, gif, bmp, tiff; up to 5 MB, a bigger one is
  kept as a row "Image too large").
- `clipboard.maxImages`: most images in the history (0 or more); the oldest go first, also once the
  images add up to more than 256 MiB.
- `clipboard.onPick`: what Enter and a click do: `"paste"` (copy, then paste into the window below)
  or `"copy"`; Shift+Enter does the other.
- `clipboard.pasteKeys`: the keys a paste sends: `"shift-insert"` (the entry also goes on the
  PRIMARY selection, which many terminals paste on Shift+Insert; when that fails, the `"auto"`
  keys), `"auto"` (Ctrl+Shift+V in `terminals`, else Ctrl+V; images always Ctrl+V), `"ctrl-v"` or
  `"ctrl-shift-v"`. Only `"shift-insert"` sets PRIMARY.
- `clipboard.terminals`: app ids (as the compositor reports them, any case) that get Ctrl+Shift+V
  under `pasteKeys` `"auto"` (and when Shift+Insert falls back to it). A list you set replaces the
  default list, so copy the defaults you want to keep.
- `clipboard.pasteDelay`: ms between the window getting the keyboard back and the keys (0 to 2000).

#### display

- `display.enable`: the display module: brightness of the laptop's panel, external monitors (DDC/CI)
  and the keyboard light, as the display panel and its dock icon, the brightness keys (`myelin ipc
  call brightness`) and their peeks. `false` turns it off.
- `display.step`: percent per brightness key, and per scroll tick or Left/Right key on the display
  panel's sliders (1 to 50).
- `display.min`: the lowest level of the laptop's panel, in percent (0 to 100, through
  `display.exponent`); never below one raw step, so the panel never goes black.
- `display.ddc`: external monitors over DDC/CI (ddcutil).
- `display.keys`: what the brightness keys change: the display on the `"focused"` output (all when
  that output has none) or `"all"` displays; with the display panel's Linked on, the others follow
  the focused one either way.
- `display.exponent`: the laptop panel's curve: level = (raw / max) ^ (1 / exponent), like
  `brightnessctl -e` (1 to 10; 1: linear; brightnessctl's is 4). External monitors and the keyboard
  light are always linear.

#### launcher

- `launcher.enable`: the Launcher panel and its dock icon: apps, the calculator and the command
  mode. `false` turns it off: the usage and command-history files are neither read nor written.
  Links in notifications still start, each in its own scope.
- `launcher.terminal`: the command an app with `Terminal=true` and a command run with Shift+Enter
  run in; the command is appended. Words split on spaces; quotes group (`'…'` as written, `"…"` with
  `\` before `"`, `\`, `` ` `` or `$`), a backslash keeps the next character; no variables or `~`.
  E.g. `"foot -e"`, `"kitty --"`, `"alacritty -e"`.
- `launcher.calculator`: `"prefix"` (`=` typed first switches to the calculator), `"auto"` (also any
  typed text that is a calculation, its result above the apps; qalc only in the calculator) or
  `"off"` (`=` is plain text).
- `launcher.qalc`: use qalc, when it is on `PATH`, for what the built-in calculator can't read.
- `launcher.run`: the command mode (`$` typed first); off, `$` is plain text (and
  `launcher.shiftEnter: "run"` runs nothing).
- `launcher.tab`: `"mode"` (Tab switches between apps, calculator and command, Shift+Tab back) or
  `"next"` (Tab and Shift+Tab move the selection like Down and Up).
- `launcher.rows`: rows the list shows before it scrolls (a whole number, at least 1); the panel's
  height limit still applies.
- `launcher.frecency`: days after which a launch counts half as much in the order of the apps (at
  least 1; see Launcher).
- `launcher.history`: commands kept for the command mode's Recent list (a whole number, at least 0);
  0 keeps none and empties the file, a lower number shortens it at once.
- `launcher.shiftEnter`: Shift+Enter in the app search: `"workspace"` (the selected app on a new
  empty workspace) or `"run"` (the typed text as a command).
- `launcher.escape`: `"clear"` (Esc empties the field, closes on an empty one) or `"close"` (Esc
  closes at once). The clipboard's and the settings page's search fields follow it too (in a
  settings group, Esc on the empty field goes back to the groups first).

#### media

- `media.enable`: MPRIS: the Media panel and its dock icon, the `media` IPC target, and a playing
  player holding the idle stages off (`idle.inhibitWhenPlaying`). `false` turns them off.
- `media.players`: how many players the media panel shows as chips (1 to 20); with more, a `+n` chip
  opens the rest as a list.
- `media.ignore`: players never shown, by name in any case: an MPRIS player's identity (`Firefox`),
  desktop entry or bus name (`kdeconnect` for org.mpris.MediaPlayer2.kdeconnect.*). An ignored
  player is no current player for the `media` IPC target, keeps no media dock icon under
  `dock.media` `"auto"` and doesn't hold the idle stages off.

#### network

- `network.enable`: the network module; `false` turns it off.
- `network.rows`: rows the Wi-Fi and Bluetooth lists show before they scroll; a fraction shows that
  part of the next row, all of it under the fade, as a hint that the list scrolls (3.5: three rows
  and half of the fourth). The panel's height limit still applies.
- `network.rowsFixed`: the lists keep the height of `network.rows` with fewer rows or none (and with
  the radio off), so the buttons under them never move; `false`: a short list shrinks to its rows. A
  card (a join form) grows the Wi-Fi list either way.
- `bluetooth.enable`: BlueZ: the Bluetooth part of the Network panel and the pairing prompts and
  peeks. Needs `network.enable` (the panel and the pairing peek are the network module's). `false`
  leaves Bluetooth to another tool, the pairing agent too.
- `bluetooth.agent`: the shell is BlueZ's pairing agent (codes, devices pairing from their side,
  service requests). `false` for a system that runs its own agent (e.g. blueman); without any agent
  only devices that need no code pair. Also off while `bluetooth.enable` or the network module is
  off (the prompts live in the network view and the pairing peek). See Bluetooth pairing.

#### notifications

- `notifications.enable`: the shell is the notification server (org.freedesktop.Notifications): the
  notifications' peeks, the Notifications panel with the dock's bell, the history, Do not disturb,
  the `notifications` IPC target and the shell's own notifications (a launch or a Wi-Fi join that
  failed, a low battery). `false` leaves notifications to another daemon (mako, dunst); the NixOS
  module then installs no D-Bus activation for the name. See Notifications.
- `notifications.popups`: `"queue"` (one peek at a time, the others wait) or `"replace"` (a new one
  replaces the one showing; a non-critical one never replaces a critical one).
- `notifications.respectAppTimeout`: an app's own timeout wins over `timeout` (not for critical
  ones).
- `notifications.timeout.low`: ms the peek of a low-urgency notification shows (2.5 s); 0: until
  clicked or dismissed (only with `stickyNormal: "stay"`).
- `notifications.timeout.normal`: ms the peek of a normal notification shows (5 s); 0: until clicked
  or dismissed (only with `stickyNormal: "stay"`).
- `notifications.stickyNormal`: a non-critical notification without a timeout (the app's 0, or
  `timeout` 0): `"cap"` shows it for the normal timeout (5000 if that is 0), then it waits in the
  history; `"stay"` keeps it on the peek.
- `notifications.repeekOnUpdate`: an app updates a notification that already peeked: peek it again
  when its summary changed (`"summary"`), on any change (`"always"`) or `"never"`. A change of the
  progress alone never peeks again.
- `notifications.dedupeWindow`: ms in which the same app, text and urgency again is dropped (the
  peek showing it gets its time again); 0: off.
- `notifications.clickOpens`: what a click on the peek of a notification without actions opens, as
  rules `{ "app": …, "summary": …, "open": … }`. `app` is the app name the notification carries
  (niri's own: `"niri"`), `summary` its title; each is compared as the whole text, any case, and one
  left out matches anything (a rule needs at least one of them). The first rule that matches opens
  its `open` state (a name as for `island open`); without a match the notifications view opens, and
  so it does with a name that isn't a state or a state that is off (a warning in the log). A list
  you set replaces the default list, so copy the default rule to keep it; an invalid rule (an
  unknown key, an empty or non-text `app`/`summary`, no `open`) makes the whole list fall back to
  the default, with a warning. `[]`: no rules. In the notifications view, Enter on an entry without
  a default action (or a click on it once selected) opens what its rule names, else nothing.
- `notifications.dnd.allowCritical`: critical ones still peek during Do not disturb.
- `notifications.dnd.duration`: minutes Do not disturb stays on after the switch in the
  notifications view (or IPC `dnd`) turned it on, then it turns itself off; 0: until turned off.
- `notifications.dnd.steps`: minutes of the buttons under Do not disturb in the notifications view
  ("+1h", "+3h"): each adds its minutes to the end (from now while it is off or on until turned
  off); "−1h" before them takes the first one's minutes off the end (only while it is on with an
  end; an end at or before now turns it off); the ∞ button after them keeps it on until turned off.
  `[]`: only ∞.
- `notifications.dnd.morning`: `HH:MM`: an "Until HH:MM" button after the time buttons under Do not
  disturb in the notifications view, on until the next such time; `""`: no such button.
- `notifications.history.keep`: `"dismissed"` (an entry stays until dismissed or cleared) or
  `"timeout"` (it goes when its peek times out, like mako; critical ones, ones without a timeout and
  ones that never peeked stay).
- `notifications.history.persist`: keep the history across restarts (see Notifications).
- `notifications.history.max`: most entries in the history (at least 1); older entries go.
- `notifications.history.maxAgeDays`: days an entry stays in the history (0: no limit); older
  entries go.
- `notifications.history.group`: group the history by app.
- `notifications.history.criticalFirst`: critical entries (and, grouped, the apps holding one) first
  in the notifications view; `false`: newest first, critical ones too.
- `notifications.history.click`: a click on an entry in the notifications view: `"select"` selects
  it (four lines of the body, its actions), a click on the selected one runs its default action;
  `"action"` runs it at once (and selects it).

#### power

- `power.enable`: the Power panel and its dock icon: the battery's line, the session's actions and
  the power profile of power-profiles-daemon (not asked while off). `false` turns it off; the bar's
  battery stays.
- `power.actions`: the panel's action tiles by name, in their order: `awake`, `lock`, `sleep`,
  `restart`, `shutdown`, `logout` (the default names all six; leave a name out to drop its tile). An
  unknown name is left out with a warning; `[]` leaves the panel without tiles. A name given twice
  keeps its first place, with a warning.
- `power.confirm`: how Restart, Shut down and Log out ask before they run (Awake, Lock and Sleep
  never ask): `"hold"` runs once the pointer or Enter is held on the tile for 600 ms (the label says
  Hold while a ring fills; letting go first or leaving the tile cancels), `"twice"` turns the label
  into Again for 2 s and runs on a second click or Enter, `"off"` runs on the first click.

#### server

- `server.enable`: the Server panel and its dock icon, red while a server is down or can't be read.
  Off by default.
- `server.sources`: where the panel reads its servers from, a list of objects with `kind` and
  optionally `name` (the server it belongs to; sources with the same name add up to one server: the
  numbers from the first that has them, the services of all) and `interval` (seconds between reads
  while the panel shows). `{ "kind": "local" }`: this machine (named by its host name, every 5 s):
  CPU, memory, uptime and load from /proc, the disk of `mount` (default `/`, through `df`), and
  `units`, systemd units whose state shows as services (`user`: true for the user's own). `{ "kind":
  "prometheus", "url": … }`: instant queries for a node_exporter target (every 15 s): `selector`
  (default `job="node"`) goes where a query says SEL, `queries` replaces any of up, cpu, mem, disk,
  uptime, load (the defaults: node_exporter's metrics), `services` lists `{ "name", "query" }` (1 or
  more: running, 0: stopped). `{ "kind": "node", "url": … }`: a node_exporter's /metrics itself
  (every 10 s; CPU from the second read on; `mount`, default `/`). `{ "kind": "glances", "url": …
  }`: a Glances web server's API, version 4 or 5 (every 5 s; `mount`). `{ "kind": "kuma", "url": …,
  "slug": … }`: an Uptime Kuma status page's monitors as services (every 60 s). Glances and Uptime
  Kuma are not tested against a live server. All four take `user` + `passwordFile` (Basic) or
  `tokenFile` (Bearer): files holding the secret, read at each request, never the secret itself;
  with them the url must be https (or loopback), and an answer from another host (a redirect) stops
  that source until its settings change. `{ "kind": "command", "command": [...] }`: a program of the
  user's (argv, every 30 s, named "server") whose last line of output is a JSON object `{
  "reachable", "uptime" (seconds), "cpu", "mem", "disk" (%), "load", "services": [{ "name",
  "running" }] }` (any field may be left out; a service may give `state`: up, down, pending,
  maintenance or unknown instead of `running`); what it prints is never logged, and a command reads
  its own secrets (its arguments show in the process list). A bad item makes the whole list fall
  back to the default, with a warning.
- `server.metrics`: the numbers in the line under a server's name, in this order: `"uptime"`,
  `"cpu"`, `"mem"`, `"disk"` (%), `"load"` (the 1-minute load). One a source doesn't give is left
  out.
- `server.background`: seconds between reads while the panel is closed (never more often than a
  source's `interval`), so the dock icon turns red when a server goes down. `0`: read only while the
  panel shows.

#### sound

- `sound.enable`: the sound module (PipeWire): the sound panel and its dock icon, the volume keys
  (`myelin ipc call volume`), the volume and output peeks. `false` turns it off.
- `sound.step`: percent per volume key, and per scroll tick or Left/Right key on the sound panel's
  sliders (1 to 50).
- `sound.max`: the highest volume set from the shell, in percent (100 to 150): above 100 boosts the
  output past its own full level; the sliders then mark 100 %.
- `sound.mic`: while an app records from a microphone: on the sound panel the apps' names and the
  default input's volume and mute; on the bar a mic glyph before the tray icons of the first `tray`
  part (the tray module's: none without one, with `tray.enable` false or without that module),
  naming the apps on hover and opening the sound panel on a click. `false` hides both.

#### tray

- `tray.enable`: the tray: the bar's `tray` part, the tray list and `myelin ipc call tray list`.
  `false` turns it off; off at start, the shell never registers with the session's tray (the status
  notifier watcher), so another bar's tray can take it; turned off at run time, it stays registered
  until the shell restarts. The mic glyph (`sound.mic`) is drawn in the tray part, so it goes too.
- `tray.hide`: tray items not shown, by id or title (any case; `myelin ipc call tray list` shows
  both).
- `bar.tray.tint`: `"accent"` draws the tray icons and the mic glyph (`sound.mic`) in the accent
  colour, `"mono"` in the dim text colour (the icons: their own colours under the pointer and while
  an item asks for attention; drawn by a shader, so the software renderer shows them in colour);
  `"color"` the icons always in their own colours, the glyph in the text colour.
- `bar.tray.max`: most tray icons on the bar (a whole number; the mic glyph doesn't count); the
  others fold into `+n`. `0`: no count limit, they fold only when the bar would pass 60 % of the
  output.

#### vpn

- `vpn.enable`: the VPN panel and its dock icon (green while a VPN is connected). Off by default.
- `vpn.sources`: the VPN sources the panel shows, in this order: `"nm"` (NetworkManager's VPN and
  WireGuard profiles), `"tailscale"`, `"command"` (`vpn.command.*`). A source listed shows even when
  it isn't there (with what is missing). `[]`: each source found, in that order: NetworkManager when
  it has a VPN or WireGuard profile, Tailscale when `tailscale status` answers (in any state), the
  command when `vpn.command.status` is set; one not found is looked for again when the panel opens
  (at most every 30 s). A bad item makes the whole list fall back to `[]`, with a warning.
- `vpn.rows`: rows a source's list shows before it scrolls.
- `vpn.exitNodes`: which Tailscale exit nodes the list shows, after "No exit node" and the tailnet's
  own (by host name): `"city"` one row per city of the located ones (Mullvad's; the one in use
  there, else the online one of highest priority), `"all"` each located node as "City (host)",
  `"own"` only the tailnet's own.
- `vpn.command.name`: the command source's title, beside other sources.
- `vpn.command.status`: a command (a list: the program and its arguments) whose last line of output
  is the VPN's state as waybar's custom-module JSON (`text`, `alt`, `class`, …), with optional
  `connected` (true or false; else `class` or `alt` `"connected"`), `location`, `server` (the
  current server's name), `servers` (`[{ "name": …, "latency": 12 }]`, latency in ms or a text) and
  `killSwitch` (true or false). Run every `vpn.command.interval` seconds under `timeout 10`. What it
  writes is never logged. A bad line or a failure keeps the last good state and shows "No status".
  Arguments show in the process list (`ps`): a command reads its own secrets, never from its
  arguments.
- `vpn.command.interval`: seconds between runs of `vpn.command.status`; 0: it runs once and keeps
  writing a line per change (restarted when it ends).
- `vpn.command.up`: the command that connects (under `timeout 30`). An element that is exactly
  `{server}` becomes the server's name as one argument (a server picked in the list; for the switch
  the current or last one, left out when none is known); servers can be picked only when it has one.
  The switch shows with `vpn.command.up` and `vpn.command.down` set.
- `vpn.command.down`: the command that disconnects (under `timeout 30`).
- `vpn.command.killSwitch`: the command that turns the kill switch on or off; an element that is
  exactly `{state}` becomes `on` or `off`. The kill switch shows only with it set and `killSwitch`
  in the status.

#### wallpaper

- `wallpaper.enable`: the shell draws the wallpaper, with its picker and the `wallpaper` IPC target;
  `false` for another wallpaper tool (swww, hyprpaper or similar). See Wallpaper.
- `wallpaper.folder`: the picker's folder, an absolute path or `~/…` (`~` is the home folder).
- `wallpaper.default`: the image shown while nothing has been picked (and when the pick can't be
  loaded at start); `""`: only the colour.
- `wallpaper.fill`: for images of another shape than the monitor: `"cover"` (covers it, cropping),
  `"contain"` (the whole image, bars in the colour) or `"center"` (native size).
- `wallpaper.color`: behind the image, and alone while there is none.
- `wallpaper.transition`: ms of the crossfade to a new image (0 to 5000; 0: at once).
- `wallpaper.confirm`: `false`: moving in the picker sets the image after a short pause (on All
  screens every monitor's), Enter and Esc close it; `true`: moving only selects, Enter keeps the
  image and Esc puts back the one before (see `wallpaper.preview`).
- `wallpaper.preview`: with `wallpaper.confirm`: the desktop shows the image selected in the picker
  before Enter; `false`: only after it.
- `wallpaper.openOn`: where the picker's screen control starts (more than one monitor,
  `wallpaper.perScreen`): `"all"` (All screens) or `"island"` (the island's monitor).
- `wallpaper.rotate`: `"off"`, `"timed"` (every `interval` minutes) or `"login"` (see Wallpaper).
- `wallpaper.interval`: minutes between timed changes (1 to 10080, a week).
- `wallpaper.perScreen`: each monitor its own image, the picker with a screen control for more than
  one; `false` sets every monitor at once (see Wallpaper).
<!-- keys: end -->

## Develop

```sh
nix develop
quickshell -p shell                        # runs from source, reloads on save
bash nix/qmllint.sh shell $QML_DIRS        # same lint as `nix flake check`
nix build .#plugin                         # the native QML modules alone
nix run .#locktest                         # the lock screen in a nested niri (see Lock)
nix run .#gallery                          # every state as PNGs for the design pass (below)
nix run .#update-icons                     # regenerate shell/theme/Icons.qml (see Icons)
nix run .#update-modules                   # regenerate shell/generated/Modules.qml, Panels.qml, PartViews.qml, Mains.qml (see Layout)
nix run .#update-deps                      # regenerate what derives from packaging/deps.json
nix run .#update-packaging                 # regenerate the AUR and Debian packages' lists (see Layout)
nix run .#update-settings-docs             # regenerate the settings key reference (see Settings)
```

`nix develop` builds the plugin and sets `QML_IMPORT_PATH` to it, so `quickshell -p shell` finds
`Myelin.Bluez`, `Myelin.Logind` and `Myelin.Keyboard`; after a change in `plugin/`, leave and re-enter the shell to
rebuild it.

### Gallery

`nix run .#gallery` renders every view and state (the scenarios in `nix/gallery/scenarios.json`)
at 2x in a nested niri and writes `~/myelin-gallery/myelin-gallery-<date>/` (cropped PNGs per
`<state>/<scenario>`, `index.html`, `tokens.md` with the Theme values, palette, fonts and layout
settings, `coverage.md`) and a zip of it next to it. Keep the pointer out of the nested window
while it runs. The views are the package's own; the services are fixtures
(`nix/gallery/services/`, a module's in its `gallery/` folder; same interface, data from
`nix/gallery/world.json` plus each scenario's overrides), so the run reads and changes nothing of
the session (own XDG folders, own session bus,
no system bus).

```sh
nix run .#gallery -- --only bar/default    # one scenario first (no zip)
nix run .#gallery -- --only bar/,launcher/keys   # every bar/ scenario and launcher/keys (a comma list)
nix run .#gallery                          # all of them, then the zip
nix run .#gallery -- --settings ~/.config/myelin/settings.json   # with your settings
nix run .#gallery -- --list                # the scenario names
nix run .#gallery -- --hold                # open the gallery shell, show scenarios by hand (prints the command)
```

`--offscreen` renders without Wayland and with the software renderer (no transparency, no rounded
image clipping): a draft for smoke tests, never zipped. A view that gains a state needs a scenario
and a line in `nix/gallery/coverage.json`; a service that gains a member the views use needs it in
its fixture too (the flake check lints the gallery config and fails on a missing one).

A scenario's steps open views, call their functions, set properties, type, scroll, and move the
pointer: `["hover", spec]` onto a Text by its text or an item by a property's value, skipping what
the pointer can't reach (no size, or faded out like a row's folded buttons), with `nth` (the nth
match from the top left), `in` (only under another spec's item), `at` (where on the item) and
`moves: 2` (a second move, which selects a row as a moving pointer does); `["press", spec]` in
`late` holds the button down for a pressed look; `["key", name, mods]` presses a key with
modifiers. The full list is at the top of `nix/gallery/shell.qml`.

The look matrix is written once: `looks` at the top of `scenarios.json` names fixed settings and
world overlays (`light`, `classic`, `scale-min` 0.8, `scale-max` 1.5, `narrow` 853x480, `short`
1280x720, `wide` 3440x1440), and a scenario's `"looks": ["light", "wide"]` adds
`<name>@light` and `<name>@wide` right after it. The build expands them
(`nix/gallery/expand.py`) and fails when a scenario sets a key its look sets. The flake check
`gallery-scenarios` also fails on a duplicate name, a `use` naming no set, a coverage line naming
no scenario, and a scenario missing from `coverage.json` (a look's variant may be listed there).

### Colour roles

Views and widgets name colours only by role (`shell/theme/Theme.qml`), never by palette key or as
a literal, so a later theme generator can fill the roles. The roles follow the design ("Colour
roles"). Theme fills them from one of two colour sets (`theme.source`): libadwaita's
colours in GNOME's style with GNOME's accent (`"gnome"`, see "Colours from GNOME"), or the
palette, mapped by hand (`"palette"`). No name starts with `on`: QML reads a property `onFoo`
beside a property `foo` as a signal handler and it silently stays black, so the design's `on…`
roles are `ink…` here.

The accent has two roles: `accent` for fills (and anything carrying `inkOnAccent`), `accentInk`
for text, glyphs, lines and dots alone on a surface. With `"gnome"` the second is libadwaita's
standalone colour (`shell/theme/Oklab.js`): the fill's OKLab lightness raised to at least 0.85 in
the dark style, lowered to at most 0.5 in the light one, then each sRGB channel clamped; good,
warn and bad are made the same way from libadwaita's success, warning and error fills (dark:
`#26a269`, `#cd9309`, `#c01c28`; light: `#2ec27e`, `#e5a50a`, `#e01b24`). The selected segment
of a toggle group is `selection` grey, not the accent.

| Design role | Theme | GNOME dark | GNOME light | From the palette |
|---|---|---|---|---|
| surface | `surface` | `#2e2e32` (header bar) at `island.opacity` | `#ffffff` (header bar) at `island.opacity` | `surface` at `island.opacity` (97 %) |
| sunken | `sunken` | `#252529` (secondary sidebar, backdrop) at `island.opacity` - 1 % | `#f3f3f5` (secondary sidebar) at `island.opacity` - 1 % | `background` at `island.opacity` - 1 % (96 %) |
| (lock screen, opaque) | `ground`, `surfaceSolid`, `borderSolid` | `#252529`, `#2e2e32`, white 15 % over `#2e2e32` | `#f3f3f5`, `#ffffff`, text 15 % over white | `background`, `surface`, `muted` |
| selection, hover | `selection`, `hover` | white 12 %, 6 % | RGB 0 0 6 at 12 %, 6 % | `selection`, at 50 % |
| border | `border` | white 9 % | RGB 0 0 6 at 9 % | `muted` at 60 % |
| onSurface, onSurfaceDim, onSurfaceMuted | `ink`, `inkDim`, `inkMuted` | white, 72 %, 55 % | RGB 0 0 6 at 80 %, 67 %, 55 % | `textBright`, `text`, `text` at 70 % |
| accent (fills), onAccent, accentSoft | `accent`, `inkOnAccent`, `accentSoft` | GNOME's accent (`#3584e4` blue, ...), white, accent at 16 % | the same | `accent`, `background`, `accent` at 16 % |
| (a lit tile) | `accentLit` | accent at 28 % | the same | `accent` at 28 % |
| accent (text, icons, lines) | `accentInk` | the accent's standalone colour (blue: `#81d0ff`) | the same, light style (blue: `#0461be`) | `accent` |
| good, warn, bad | `good`, `warn`, `bad` | `#78e9ab`, `#ffc252`, `#ff938c` | `#007c3d`, `#905400`, `#c30000` | `green`, `yellow`, `urgent` |
| (a switch's knob) | `knob` | white | white | `ink` |
| fill, fillSubtle, track | `fill`, `fillSubtle`, `track` | `ink` at 7, 5, 10 % | the same | the same |
| (dividers), dotIdle | `divider`, `hairline`, `dotIdle` | `ink` at 12, 8, 36 % | the same | the same |
| (controls: segmented track border, hovered button) | `fillBorder`, `lift` | `ink` at 6 % | the same | the same |
| (controls: held button) | `pressShade` | black at 15 % | the same | the same |
| (danger button) | `badSoft`, `badBorder` | `bad` at 12, 30 % | the same | the same |
| (groove separator) | `grooveDark`, `grooveLight` | black 50 %, `ink` 7 % | black 15 %, white 90 % | black 50 %, `ink` 7 % |
| (lock screen over the wallpaper) | `lockDim` | black 50 % | `ground` at 60 % | black 50 % |
| (side monitors' notch) | `sideBackground`, `sideDotActive` | `ground`, `ink`, at 85 % | the same | the same |

The accents (libadwaita's `accent_bg_color`): blue `#3584e4`, teal `#2190a4`, green `#3a944a`,
yellow `#c88800`, orange `#ed5b00`, red `#e62d42`, pink `#d56199`, purple `#9141ac`, slate
`#6f8396`.

### Controls and patterns

The island is built in layers (design, "Components"), each using only the ones above it:
`shell/theme/` (colour roles, sizes, motion, icons) beside `shell/lib/` (`qs.lib`, small
libraries: `Format.percent`; `Markup.plain`, `firstLine`, `decode` and `escaped` for notification
and tooltip markup; `Log.warnOnce`; `Paths.state`, the state folder, `Paths.expand`, a path with `~`
as the home folder, and `Paths.prepare`, which makes
a folder (0700) and its files (empty, 600) where missing, before they are read; `StateFile`, a state
file read once and written whole (the user gives `parse`, `serialize` and `loaded`; nothing is
written before it was read, never when `parse` refused it, and saves in one turn write once); the
types `Job`, a one-shot command (its `input` goes to stdin once, so secrets stay off the command
line), and `Supervised`, a long-running one restarted after a crash with a
backoff; `Nmcli`, nmcli's formats (passwd-file values, terse fields, error lines); `RowFocus`, the keyboard focus moving between a panel's rows on Up and Down; `Reveal`, a
list scrolled so its selected row shows with room past it (the callers give `Theme.scrollAhead`
rows); `Steps`, a
level moved by a slider or a key (whole percents, by a step, never past its top); `WheelSteps`,
wheel events as one step per notch (a touchpad's small deltas added up); they import
only QtQuick, QtQml and Quickshell modules, a rule
`nix/modules/gen.py` checks; Settings and the registry don't use them, since the settings check
loads those two without `lib/`), `shell/controls/` (module `qs.controls`:
`Button` with `kind` primary / secondary / danger, `IconButton`, `Segmented`, `Chip`, `Switch`,
`Slider`, `Stepper` (a number with − and +, its unit, held to repeat), `Field`, `Tile`, `FocusRing`: the ring a control shows while it has the keyboard focus), `shell/patterns/` (`qs.patterns`: `ItemRow` with its slots lead,
title, subtitle (mono for a key path), tag, trailing and actions and a mark (a dot before the title), `LevelRow`, `Section`, `EmptyState`,
`ScrollFade`, `HoverSelect`, `KeyHelp`: a panel's keys, one line each, from one list the panel
declares; it opens on F1 or `?` and closes on any key by itself; `ListBox`: a panel's list of rows,
as tall as its rows up to the room left for it and an optional row count, then it scrolls under a
`ScrollFade`), the island's shell (`shell/island/`; `PanelView` is the base of every panel,
`ListPanel` one with a search field over one list of rows: the keys that move the selection, Esc
on the field and the room for the list) and the views (`shell/island/views/`). Views
compose: they set no colour, size, radius or animation of their own (every size is a Theme token,
which applies `island.scale` once through `Theme.px()`; `shell/widgets/` Icon, Label,
ScrollingLabel (a line that scrolls while it doesn't fit), Hairline, Picture and Swatch are
primitives every layer may use); when one needs a new look, a
control or pattern grows a property. A row's actions show only while the pointer is on it or it is
selected (`actionsOnSelect: false`: only under the pointer); `leadSlot` gives every row of a list
the same lead box, `expanded` lets a row's title wrap and shows its `media` (a picture). A
`Field` can carry a `note` and a `trailing` control, and in a list field Delete at the end of
the text is `deleteItem`; an `IconButton` with `confirm` turns into
a red button with its confirm text on the first click and acts on the second. Controls take their own clicks (their TapHandler grabs the press), so a row never needs
to check where a click landed. The pattern is `ItemRow`, not `Row`: `import qs.patterns` would
otherwise hide QtQuick's `Row`.

### Icons

Every glyph the island draws is a [Lucide](https://lucide.dev) icon: `shell/theme/Icons.qml` holds
one SVG path per icon (`Icons.wifiOff`, ...), which `widgets/Icon.qml` strokes in a role colour.
App and tray icons come from the icon theme. `Icons.qml` and `LUCIDE-LICENSE` are generated from the
npm package `lucide-static` (`nix/icons.nix`, `nix/icons/gen.py`) and committed. To add an icon, put
its Lucide name in `nix/icons/names.txt` and run `nix run .#update-icons` in the repo; the flake
check `icons-current` fails while the committed files differ from a fresh generation.

## Layout

- `shell/shell.qml`: the lock screen (its first child), picks the main monitor, an idle dim per
  monitor, IPC handler, feeds the core's events (the keyboard layout) to `Peeks`, the modules'
  runtimes (`generated/Mains.qml`), the idle countdown (`island/IdleCountdown`)
- `shell/island/`: `IslandState` (current mode, pinned or hover-opened, the peek showing), `Peeks`
  (which event peeks and when: priorities, the fullscreen rule, whose turn it is), `PeekSource`
  (a source of peeks waiting for their turn, a module's) and `PeekContent` (a wide peek kind's
  content, a module's), `Island`
  (layer surface, input mask, hover, auto-close), `IslandBody` (the morphing island, Escape),
  `IslandShape` (its outline: edge sheet or floating bar, the dock's lip, the panel's frame
  and tab, the separator, the shadow), `Dock` and `DockItem` (the icons under the bar), `Caption`
  and `CaptionSource` (the caption slot in the bar's centre and what a hovered item puts there),
  `ClickCatcher` (closes a pinned state on a click outside), `Focus` (moves the keyboard focus
  to a pinned island on another monitor and back), `views/` (one file per state), `bar/` (the
  bar's parts, one file each on the base `BarPart`: `WorkspacesPart`, `ClockPart`, `LayoutPart`
  and `BatteryPart`; `Zone` and `Slot`, a zone of parts and one part in it with its divider;
  `BarCaption`, the caption slot);
  `SideStrip` is the notch on the other monitors (their workspaces' dots: hover, click, wheel)
- `shell/registry/`: `Views`, the list of the island's views, the core's and the modules' panels
  (ids, titles, dock icons, groups, order, the setting that turns each on) that IslandState, the
  dock, the IPC and the settings rules read; `PeekKinds`, the peek kinds, the core's and the
  modules', each a `PeekSpec`; `BarParts`, the bar's parts, the core's and the modules', each a
  `BarPartSpec` (name, default zone and place there, whether it shows a status or folds), that the
  defaults of `bar.left`, `bar.center` and `bar.right` and the names they take come from;
  `CoreSettings`, the core's settings keys (each a `Key`: default, rule, description); the types
  a module's manifest is made of (`ModuleSpec`, `Key`, `PanelSpec`, `BarPartSpec`, `PeekSpec`)
- `shell/modules/<name>/`: a module, one feature in one folder, with its manifest `Module.qml`
  and its gallery fixtures in `gallery/`: `network` (`Network`, NetworkManager; `Bluez`, Bluetooth,
  named so because `Bluetooth` is Quickshell's singleton; `NetworkView`; `PairingSource`,
  `PairingPeek`, `PairKinds.js` and `PairAnswers`: the Bluetooth pairing request as a peek source,
  its peek's content, its kinds, and its buttons, shared by the network view and the pairing peek;
  `BtState.js`, a Bluetooth device's state, and `JoinRules.js`, the join form's rules, both shared
  with the gallery fixtures), `display` (`Brightness`: the panel's backlight, the keyboard light,
  both through logind, and external monitors, ddcutil; `Outputs.js`, which display is on which
  output, shared with the fixture; `DisplayView`), `sound` (`Audio`, PipeWire; `Sinks.js`, an
  output's name and kind and the step and limit rules, shared with the fixture; `SoundView`;
  `MicProvider`, Bus's microphone provider), `media`
  (`Media`, the MPRIS players and the current one; `Players.js`, the rules it, the view and its
  gallery fixture share; `MediaView`; `MediaProvider`, Bus's media provider), `wallpaper`
  (`Wallpapers`, the wallpaper folder and the picks; `WallpaperWindow`, the wallpaper surface of one monitor, not part of the island; `WallpaperView`,
  the picker; `WallpaperProvider`, the wallpaper for `Bus`), `notifications` (`Notifications`,
  the notification server: queue, Do not disturb, mutes, history, with `NotificationEntry`, one
  notification, and `NotificationStore`, its files and image cache; `NotificationsView`;
  `NotificationSource`, the queue as a peek source with its peek rules and the while-open rule;
  `NotificationPeek` and `SummaryPeek`, its peeks' contents, with `NotificationPeeks`, what they
  and the source read of the queue), `power` (`Power`, the session's actions and the profile of
  power-profiles-daemon; `PowerView`), `launcher` (`Apps`, the search and ranking, with `AppUsage`,
  the frecency and command history files; `Calculator`, with `Calc.js`, the calculator;
  `LauncherView`), `clipboard` (`Clipboard`, the clipboard history, with `clipboard.sh`, the
  watcher's per-copy script and every cliphist call; `Clip.js`, the entries' parsing and search,
  shared with the gallery fixture; `ClipboardView`), `tray` (`Tray`, the status notifier items;
  `TrayPart`, its bar part, the part that folds, with `TrayItem`, one icon; `TrayView`, the list of
  the folded ones), `vpn` (`Vpn`, the sources and the panel's state, with `VpnModel.js`, what it
  derives from them, shared with the gallery fixture; `VpnCommand`, the command source, with
  `WaybarJson.js`, its formats; `VpnNm`, NetworkManager's profiles, with `NmProfiles.js`, nmcli's list and
  failures; `VpnTailscale`, with `TailscaleStatus.js`, its status and exit nodes; `VpnView`) and
  `server` (`Server`, the singleton: one `ServerSource` per entry of `server.sources`, merged by
  `ServerModel.js`, shared with the gallery fixture; `ServerLocal`, this machine, with `ProcStats.js`;
  `ServerCommand`, a status command; `ServerRemote`, the HTTP kinds, through `ServerHttp`, with
  `Prometheus.js`, `NodeMetrics.js`, `Glances.js` and `Kuma.js`; `ServerView`);
  `shell/generated/`: files written by scripts, never by hand: `Modules.qml`, every module's
  manifest, `Panels.qml`, every module panel's view, `PartViews.qml`, every module's bar part, and
  `Mains.qml`, every module's `Main.qml` (all four by `nix/modules/gen.py`, which also checks the
  modules' rules; its allowlist `nix/modules/coupled.txt`, and `nix/tests/modules-bad/`, a tree
  that breaks each rule), and `Deps.qml`, the commands checked at start (`packaging/deps.py`)
- `packaging/deps.json`: the dependency table (see Dependencies), read by `nix/deps.nix` for the
  package, the devShell and the NixOS module, with the packages' description, source URLs and the
  bundled fonts' release; `VERSION`: the version, read by CMake, Nix and the packages
- `packaging/aur/` (`myelin`, `myelin-git`) and `packaging/obs/` (the Debian package for the Open
  Build Service: `debian/`, `myelin.dsc`, `_service`): their dependency lists, versions, sources
  and licence texts are written by `packaging/distro.py` from the table and `VERSION`, each
  `.SRCINFO` by `makepkg --printsrcinfo` (both `nix run .#update-packaging`); the flake checks
  `packaging-current` and `aur-srcinfo-current` fail when a committed file differs, `aur-shellcheck`
  lints the PKGBUILDs and `debian-lint` (`nix/debian-lint.py`) reads the Debian files with dpkg and
  python-debian; `packaging/README.md` is the release checklist
- `CMakeLists.txt`: the install (see Install), with `packaging/myelin.in` (the launcher `myelin`),
  `packaging/myelin.service.in` (the systemd user unit), `packaging/fonts.conf.in` (the shell's
  fontconfig file) and `packaging/fonts/OFL.txt` (the bundled fonts' licence); `nix/package.nix`
  builds the Nix package through it
- `shell/services/`: backends as singletons with small interfaces. `Compositor` is the compositor layer (workspaces,
  window counts, keyboard layout, focused output, fullscreen), with the backends `Niri` and
  `HyprlandIpc`; `Xkb` gives a keyboard layout's short name (from `xkb-layouts.json`, which the
  build writes from xkeyboard-config with `nix/xkb-layouts.py`; run from the repo, the first two
  letters); `Spectrum` runs cava (with `cava.conf`) for the synth;
  `Launch` starts apps and commands in their own scope (the launcher's, and links in
  notifications; it watches the launcher's for a failed start); `Match.js` is the text folding
  and matching the launcher's search and the clipboard's share;
  `Tools` looks up the commands of
  the dependency table once at start; `Battery` is UPower's battery for the bar's battery part and the power panel's line, and posts the low-battery notification (`battery.low`); `Lock`
  is the lock screen's logic (PAM, logind, sleep), `Account` the user it shows (name, picture), `Idle`
  the idle stages; `GnomeTheme` reads
  GNOME's style and accent colour with dconf; `Bus` is what one part gives another without
  naming it: a provider (a `WallpaperSource`, `MediaSource`, `MicSource` or `NotifySink`: the
  wallpaper module's `WallpaperProvider`, the media module's `MediaProvider`, the sound module's
  `MicProvider` and the notifications module's
  `NotifySink`, which hands notifications to `Notifications`, each created in its `Main.qml`) registers itself while it
  exists, and the lock screen (the wallpaper), `Idle` (a player playing), the bar (the microphone in
  use), the network view (a failed join's notification, `Bus.notify`) and `Battery` (the low-battery
  notification) read only `Bus`
- `shell/lock/`: `LockScreen` (the session lock, one `LockContent` per monitor: `LockBackground`,
  and on the main one `LockField`, `LockAvatar` or `Ring`; `LeaveCurtain`, the fade after an unlock) and
  `IdleDim` (the idle dim, a `DimWindow` per monitor, its `DimShade` with the island's hole); not
  part of the island. `shell/pam/myelin`: the fallback PAM service
- `shell/theme/`: colour roles, sizes and motion (`Theme`), sRGB <-> OKLab and libadwaita's
  standalone colours (`Oklab.js`), the icons (`Icons`, generated, with `LUCIDE-LICENSE`); `shell/lib/`:
  small libraries (`Format`, `Markup`, `Log`, `Paths`, `StateFile`, `Job`, `Supervised`, `Nmcli`, `RowFocus`,
  `Reveal`, `Steps`, `WheelSteps`); `shell/controls/` and `shell/patterns/`: the controls and patterns the views
  are made of (see "Controls and patterns"); `shell/widgets/`: other shared pieces (icon, label,
  scrolling label, synth, seek bar)
- `nix/icons.nix`, `nix/icons/`: `nix run .#update-icons` (the Lucide version, `names.txt`, `gen.py`)
- `plugin/`: the native QML modules (C++), built by the top-level CMake (on Nix apart, by
  `nix/plugin.nix`): `Myelin.Bluez`, the Bluetooth pairing agent, used only by
  `shell/modules/network/Bluez.qml`; `Myelin.Logind`, the logind session (lock and unlock requests, sleep,
  LockedHint), and `Myelin.Keyboard`, Caps Lock from the seat's keyboard, both used only by
  `shell/services/Lock.qml`
- `nix/locktest.nix`, `nix/locktest/`: `nix run .#locktest`
- `nix/boot-check.nix`, `nix/boot-check/`: the flake checks `modules-none` and `modules-probe` boot
  the package's shell offscreen, without any module and with `nix/tests/modules-probe/` added, and
  check its IPC answers and its log; `nix/core.nix` reads what the core alone answers from `shell/` (its views from
  `shell/registry/Views.qml`, its IPC targets from its files outside `shell/modules/`)
- `nix/gallery.nix`, `nix/gallery/`: `nix run .#gallery` (gallery shell, fixture services,
  world and scenarios, coverage table, image generator, `patch.py` with every edit the gallery
  makes to the shell's files, `finish.py` for the crop, index and zip)

Adding a module: a folder `shell/modules/<name>/` with its manifest `Module.qml` (a `ModuleSpec`:
its settings keys, panels, bar parts, peek kinds and the tools it runs) and, for what runs while
it is on, `Main.qml`: a `Scope` with its IPC handlers (`IpcHandler`, whose `target` is a string
literal no other handler has), its `Connections` (events that peek, for one) and its own windows
(a `Variants` over the screens). The shell creates `Main.qml` while `<name>.enable` is true and
destroys it when that turns false, at run time; its panels' views too (`generated/Panels.qml`),
and its bar parts (`generated/PartViews.qml`).
Its services are created by the first file that reads them: with the module off at start they
are never created; turned off at run time, those already created keep running (still tracking
PipeWire, the MPRIS players, NetworkManager or BlueZ) until the shell restarts. So code that must
stop with the module goes in `Main.qml`, IPC handlers always: `nix/modules/gen.py` refuses one
in any other file of a module, and a `Main.qml` that is a singleton or whose root is no `Scope`.
A module whose `prefixes` leave out its name has no `<name>.enable`, so its panels never open
and its `Main.qml` never loads. A gallery fixture of one of its files (a service) goes in its
`gallery/` folder under the same name; it imports `qs.services` for `Fixture`, and the gallery's
copy of the shell uses it in place of that file (its world data and scenarios are in
`nix/gallery/`). Then `nix run .#update-modules` and `nix run .#update-settings-docs` (its keys'
reference). Removing a module: delete its folder, then the same two; a settings file's lists that
name its panels only warn, its own keys are unknown keys (remove them too). Its manifest's `deps`
entries that nothing else uses leave `packaging/deps.json` too, then `nix run .#update-deps` and
`nix run .#update-packaging` (the flake check `packaging-current` fails on a QML module entry
nothing imports).

Adding a state: a module's panel or a core view. A module's panel is a `PanelSpec` in its
manifest (`name`, `title`, `icon`, `group`, `order`, `view: Qt.resolvedUrl("XView.qml")`, a view
beside the manifest that extends `PanelView`, or `ListPanel` for a search field over a list), then `nix run .#update-modules`; it is on with its
module (`<module>.enable`). A core view (the settings page is one) is a view in
`shell/island/views/`, an entry in `core` of
the registry `shell/registry/Views.qml` (id, title, icon, group, order, the setting that turns it
on: its `enable` `""` keeps it always on), and the view in `IslandBody`'s panel frame with its
`viewId`. IslandState, the dock, the IPC and the settings (`dock.sections`) take either from the
registry: its `group` is its section in the
default dock (one of `groups`, or `""` for none), `order` its place there. An icon that shows the
state is the view's `dockLive`; a view whose icon should go for a while sets `docked` false.

Adding a part of the bar: a file that extends `BarPart` (`shown` while it has something to show;
the part that folds reads `room` and sets `count`) and a `BarPartSpec` (its name, its default zone
and `order` there, `status` for a divider, `folds`; one part folds). A module's part is a file
beside its manifest and a `BarPartSpec` in its manifest's `barParts` with `part:
Qt.resolvedUrl("XPart.qml")`, then `nix run .#update-modules`: its name is no core part's and no
other module's, it joins its zone's default, and it takes no room while its module is off. A core
part is a file in `shell/island/bar/`, a `BarPartSpec` in `core` of `shell/registry/BarParts.qml`
and its Component in `BarView`'s `parts`.

Adding a peek that waits for its turn (a request open until it is answered): a `PeekSpec` (`kind`,
`shape: "wide"`, `rank`, `opens`, `fullscreen`, `content: Qt.resolvedUrl("XPeek.qml")`, a file
beside the manifest that extends `PeekContent`) in a module's manifest, and a `PeekSource` subtype for its kinds (`bestRank`, `next()`,
`holdsIsland`, `onEnded`; `rankOf()`, `mayShow()` and `turn()` follow the spec unless it gives its own) where it should live, in the module's `Main.qml`: it registers itself
with `Peeks` while it exists. The network module's `PairingSource.qml` and `PairingPeek.qml` are
one. A peek of one event (a key, a switch) is a `PeekSpec` with `shape: "level"` or `"status"`
and `present` in place of `content`: a function from the event's data to its look
(`shell/registry/PeekSpec.qml` lists its fields); `Peeks.level(kind, data)` or
`Peeks.status(kind, data)` shows it, from a `Connections` in the module's `Main.qml`.

## License

GPL-3.0-only, see `LICENSE`. The icons are Lucide's (ISC; the ones Lucide took from Feather: MIT),
see `shell/theme/LUCIDE-LICENSE`.
