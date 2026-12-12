# Myelin: requirements

Myelin is a desktop shell built on Quickshell (nixpkgs `quickshell` 0.3.2, QML). It replaces a typical
wlroots-style tool set (waybar, fuzzel, mako, swaybg, swayidle, swaylock) and owns the desktop's theme. A system
that uses Myelin stops installing those tools, and the compositor's startup and key bindings call Myelin.

## Compositors

niri and Hyprland, both first-class. Everything compositor-specific sits behind one small layer:
- niri: IPC socket `$NIRI_SOCKET`, JSON event stream (`niri msg --json event-stream`): workspaces, windows, focus,
  keyboard layout, outputs; actions via `niri msg action …` (e.g. `power-off-monitors`).
- Hyprland: Quickshell's `Hyprland` module (IPC and events).
The rest uses Wayland protocols both support: layer-shell (bar, launcher, notifications, wallpaper),
ext-session-lock (lock), ext-idle-notify with idle-inhibit (idle).

## Theming (Myelin's job)

Myelin holds the colours and hands them to everything else; nothing else hardcodes them.
- Source: the palette in Myelin's settings (defaults below), optionally derived from the background (the
  wallpaper or a base colour), Material-You style.
- Myelin draws itself from it and writes theme files for the other apps when the colours change, each in a file
  that app includes, outside any config repo (`~/.local/state/myelin/`): alacritty (`[general] import`), niri
  (`include`), Hyprland (`source`), nvim (a colours file it loads), GTK 3/4 (`gtk.css` colours), Qt (qt6ct / Kvantum
  colours). The apps' own dotfiles keep only an include of Myelin's file.
- Fonts: a UI font and a monospace font, both settings. Defaults are the generic `sans-serif` and `monospace`.

Default palette:

| Role | Colour |
|---|---|
| background | `#0c0c12` |
| surface | `#1c1e27` |
| selection | `#323947` |
| muted (inactive borders, placeholders) | `#3f4757` |
| text | `#a5b6cf` |
| text bright (input, selected) | `#e6e8ee` |
| accent (active border, prompt, matches) | `#8aa2ff` |
| urgent (urgent border, wrong password) | `#ff6b7a` |
| green / yellow / magenta / cyan (terminal) | `#95d3af` / `#f1d8a5` / `#c79bf0` / `#98d3ee` |

## Pieces

Launcher, clipboard history (over `cliphist`), notifications (org.freedesktop.Notifications) and wallpaper (one
image on every output) do what the tools they replace do; only the look changes. Key bindings stay in the
compositor's config and call Myelin over IPC. Not obvious:
- Clipboard: no password or hidden field copied from any password manager enters the history. Managers mark such
  copies (`x-kde-passwordManagerHint: secret`, KeePassXC does); for ones that don't (Bitwarden's extension), the
  history must still drop them: e.g. honour the source's own clear-after (a copy replaced by an empty selection
  within seconds is removed from history) or a list of sources. The pick is pasted into the focused window
  (the paste key per app is a setting, e.g. ctrl+shift+v in terminals, ctrl+v elsewhere).
- Launcher ranks apps by how often they're launched.
- Notifications close after a timeout (a setting; critical ones stay until dismissed).

Idle: lock after a timeout, monitors off after a longer one, lock before sleep and hibernate (holding logind's
delay inhibitor until the lock is up); apps that inhibit idle (video) hold it off. Times in Myelin's settings
(defaults 15 and 20 min).

Lock: a solid background screen, no image, no clock; a ring in the middle while typing (muted at rest, accent while
checking, urgent when wrong; key presses light a segment). PAM through `PamContext`; the system provides the PAM
service. A crash must leave the screen locked (ext-session-lock does).

Bar: contents are Myelin's choice; data from the compositor layer, `Pipewire`, `UPower`, `SystemTray`, `Mpris`,
NetworkManager and power-profiles-daemon over D-Bus. Outputs can come and go at runtime (e.g. kanshi profiles).

## Not Myelin's

Volume, media and brightness keys stay compositor binds (`wpctl`, `playerctl`, `brightnessctl`, working while
locked; Myelin may show an OSD). Polkit prompts stay with the system's polkit agent (Myelin may take over later).
Output profiles stay with the output manager (e.g. kanshi).

## Settings: three routes, one schema

Every option (colours or the derive-from-background switch, wallpaper, idle times, notification timeout, bar
contents, clipboard rules, fonts) can be set three ways, all the same keys:
1. a dotfile, `~/.config/myelin/settings.json`, hand-written;
2. Nix: a home-manager module that writes that file, and a NixOS module that writes a system-wide one
   (`/etc/xdg/myelin/settings.json`), both from one free attribute set with the same keys, checked at build time
   by Myelin's own settings check (owner, 2026-12-11: no typed option per key);
3. Myelin's own settings page.
Layers, later wins: built-in defaults < the system file (NixOS) < the user's file (dotfile or home-manager) < the
page's own changes, kept in `~/.local/state/myelin/`. The page shows which value comes from the files and offers to
reset to it; it never writes into them (they may be read-only Nix store links). Myelin reloads on a change of any
of them.

## Running it

As a user service on `graphical-session.target` or via the compositor's `spawn-at-startup`/`exec-once`; the Nix
modules offer the service. Consumed as a flake input that follows the consumer's `nixpkgs`.
