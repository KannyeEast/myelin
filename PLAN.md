# Myelin: plan

A desktop shell in the style of Apple's Dynamic Island, for niri and Hyprland, built with quickshell.
The detailed requirements are in `requirements.md`; this file is the shape of the shell and what is
decided.

## Principle

- Generic: it runs on any machine. Everything specific to one machine or one person (monitor names, servers,
  VPN provider, colours, fonts, times) is a setting, set by the user's dotfile or Nix config, never in this
  repo. Built-in defaults are only a starting point (fonts default to the generic `sans-serif`/`monospace`).
- One floating panel, the island, on the main output (a setting, else the largest monitor). At rest it is a
  small notch at the top edge that reserves no space. When used it hovers over windows.
- Everything comes from the island: launcher, menus, notifications, media, … The same panel morphs into
  whatever is needed and shrinks back afterwards.
- Other outputs show only a small passive notch with their workspace dots: no bar, no input, no reserved space.
- Myelin replaces waybar, fuzzel, mako, swaybg, swayidle and swaylock, and owns the desktop's theme: it holds
  the colours and writes theme files that other apps include.

## Decided

- **Toolkit: quickshell (QML).** Has layer-shell, session lock, notification server, system tray with menus,
  MPRIS, PipeWire, multi-monitor, animations, IPC. amane (Rust) was considered and dropped: no tray,
  multi-monitor unchecked.
- **Compositors: niri and Hyprland**, both first-class, behind one small compositor layer: `services/Compositor.qml`
  with the backends `Niri.qml` (niri's IPC socket) and `HyprlandIpc.qml` (Quickshell.Hyprland). The focused
  window's title comes from `ToplevelManager.activeToplevel` (Quickshell.Wayland), which needs no backend.
  Everything else uses Wayland protocols both support (layer-shell, ext-session-lock, ext-idle-notify).
- **Clean seams.** Each backend is its own component with a small, fixed interface the island uses, e.g.
  `services/Audio.qml`. Swapping a backend = replacing that one file. No plugin system.
- **One native QML module, `plugin/` (`Myelin.Bluez`): the Bluetooth pairing agent.** BlueZ asks an agent over
  D-Bus and waits for its answer; QML and Quickshell can't export such an object, and the agent must sit on the
  same system-bus connection as Quickshell.Bluetooth (BlueZ hands a pairing to the agent of the bus name that
  started it). C++, public QtDBus/QtQml API only, built by `nix/plugin.nix`; the package puts it on
  `QML_IMPORT_PATH`. `services/Bluez.qml` is its only user. Anything else stays QML.
- **Settings: one schema, JSON**, at `~/.config/myelin/settings.json`. Layers, later wins: built-in defaults <
  the file (hand-written or written by the Nix module) < the settings page's changes in `~/.local/state/myelin/`.
  Reloaded on change. The page never writes into the file (it may be a read-only Nix store link).
- **Optional modules, off by default:** VPN (NetworkManager or a configurable CLI) and Server (any Prometheus
  URL plus queries). Built after the core; until then their mock views are always shown.
- **Fonts:** the island's own text uses the monospace font setting. The UI font setting is for the other apps.
- Sizes and motion come from the design draft and live in `shell/theme/Theme.qml`.

## How the island works

- One overlay layer surface per main output, exclusive zone 0 (reserving space was tried and dropped: even a
  thin strip gets in the way of browser tabs), fixed at the largest state's size and transparent elsewhere.
- Input mask = the visible island only, so clicks elsewhere reach the windows below.
- The morph is animated inside the surface; the surface itself does not resize per frame.
- Keyboard focus off at rest, on-demand/exclusive while a text field is open (launcher, clipboard search,
  Wi-Fi password and join form, Bluetooth pairing code).
- Opened by: a compositor keybind → quickshell IPC, hovering the top edge, events (notification, media).
- Lock screen is its own session-lock surface; it can look like the island.

## States (from the design draft "Island Shell v2")

1. Rest: thin notch at the top edge (16px), workspace dots only
2. Normal bar: workspaces, clock in the centre, battery (only when there is one) and tray on the right. A
   faint LED dot matrix in the free space around the clock (always shown; its columns follow the output's
   spectrum, from cava). No media title under the clock (owner: distracting); it is in the media state. Under
   the bar hangs a compact dock with status icons that open their states (sound, network, notifications,
   power, and VPN when enabled). Shown on hover; the keybind pins it
3. Launcher: search apps, ranked by how often they are launched
4. Network: Wi-Fi (incl. WPA2/WPA3-Enterprise), Bluetooth. Sound: volume, brightness sliders
5. Notifications: history
6. Clipboard: searchable history (cliphist), without password-manager copies
7. Wallpaper: picker
8. Power: lock, sleep, restart, shut down, log out (each on the first click); a profile switcher (power saver,
   balanced, performance) above them when power-profiles-daemon runs
9. Media: now playing (MPRIS)
10. VPN (optional module): status, server switcher
11. Server (optional module): status from a Prometheus URL, read-only

Bigger states (design draft section "2a, bar as header"): the bar stays where it is as a header with the dock
right under it, and the state's panel opens below the dock (so the dock icons never move), slightly narrower
than the bar and tucked behind it.

## Network

- Part 1 (built): NetworkManager through Quickshell.Networking (`services/Network.qml`). Wired row when a wired
  device exists; Wi-Fi on/off, a list scanned only while it is on screen, connect to saved, open and
  WPA/WPA2/WPA3-Personal networks (the key is saved with the new profile; a failed first attempt removes the
  profile it created), disconnect, forget. A saved network whose key changed asks for it again after a failed
  connect. Wi-Fi and Bluetooth lists open one at a time and scroll, so the panel fits the fixed surface.
- Part 2 (built): the system's `nmcli` for what Quickshell can't create: **WPA/WPA2-Enterprise (802.1X)**
  and hidden networks (`Network.join()`). nmcli is not bundled: it must match the running NetworkManager, like
  the systemd tools; without it the join entries are hidden. A new Enterprise network in the list, or "Other
  network…" under it, opens a form in place of the list (the other rows step aside): SSID and security (Open,
  Personal, Enterprise) for "Other network"; for Enterprise PEAP or TTLS, inner authentication (PEAP: MSCHAPv2,
  GTC; TTLS: PAP, MSCHAPv2, MSCHAP, CHAP), username, password, certificate (System by default, a CA file, or
  None with a "server not verified" hint), optional domain (`domain-suffix-match`) and anonymous identity. Like
  a phone's form: nothing NetworkManager accepts is refused. WPA3 Suite-B 192 (EAP-TLS), dynamic WEP and LEAP
  stay unsupported. The form keeps its values while the panel is closed; a failure clears only the password.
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
- Bluetooth through Quickshell.Bluetooth (`services/Bluez.qml`): on/off, devices, connect, search, pair, cancel
  a pairing, forget, and "Visible" (discoverable for 3 minutes, so a phone can find the machine and pair from
  its side).
- The shell is BlueZ's pairing agent (`plugin/`, setting `bluetooth.agent`, on by default; off leaves pairing
  to the system's own agent). Capability KeyboardDisplay, registered as the default agent, so it also gets
  pairings the other device starts and service requests. Covers numeric comparison (phones), passkey shown for
  typing on a keyboard, passkey and legacy PIN entry, incoming pairing and service authorization. A request
  opens the network view on its Bluetooth part with a prompt row; `myelin ipc call bluetooth accept|reject|
  submit <code>` answers it too. A device that pairs from its side or asks for a service is trusted once
  accepted, so it reconnects without asking. One agent per process survives a hot reload and registers again
  when bluetoothd restarts. BlueZ doesn't say when a later agent takes over as default; that one then gets the
  pairings the other side starts.

## Design files

The design draft (HTML prototypes from a Claude Design handoff) is not in this repo. Recreate the look, not
the structure. Colours in the draft are replaced by the palette setting.
