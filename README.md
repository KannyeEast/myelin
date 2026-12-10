# myelin

A desktop shell for niri and Hyprland in the style of Apple's Dynamic Island, built with
[quickshell](https://quickshell.org). See `PLAN.md` for the idea and the states.

## Run

```sh
nix run .                                  # start the shell
nix run . -- ipc call island toggle        # Rest notch <-> Normal bar
nix run . -- ipc show                      # list IPC functions
```

The bar's synth needs [cava](https://github.com/karlstav/cava) at runtime; the package puts it on
`PATH`, `nix develop` provides it. Joining new WPA-Enterprise (802.1X) and hidden Wi-Fi networks
needs `nmcli` on `PATH` from the system's NetworkManager; it isn't bundled, as it has to match the
running NetworkManager. Without it those entries are hidden; everything else works.

From a NixOS config: install `packages.default` and in niri's config

```kdl
spawn-at-startup "myelin"

binds {
    Mod+B { spawn "myelin" "ipc" "call" "island" "toggle"; }
}
```

IPC (`myelin ipc call island <fn>`): `toggle`, `open <mode>`, `close`, `next`, `prev`, `mode`.
`myelin ipc call settings reload` re-reads the settings file.
`myelin ipc call bluetooth <fn>` answers an open Bluetooth pairing request: `accept`, `reject`,
`submit <code>` (a passkey or PIN).

Modes: `bar`, `launcher`, `sound`, `network`, `notifications`, `clipboard`, `wallpaper`, `power`, `media`,
`vpn`, `server`. Scrolling over the bar walks through them; clicking the clock closes the island.

Services that say so in the comment at the top of their file in `shell/services/` are mocks (sample
data, nothing happens on the system); the others are real.

## Settings

Optional `$XDG_CONFIG_HOME/myelin/settings.json` (else `~/.config/myelin/settings.json`), reloaded on
change. Set only the keys you want; every other key keeps its default. Objects merge key by key, other
values replace. A value of the wrong type, a colour Qt can't read or an unknown key gets a warning in the
log and the default; a file that isn't valid JSON gets a warning and the last good settings stay.

The defaults:

```json
{
  "outputs": { "main": "" },
  "palette": {
    "background": "#0c0c12", "surface": "#1c1e27", "selection": "#323947", "muted": "#3f4757",
    "text": "#a5b6cf", "textBright": "#e6e8ee", "accent": "#8aa2ff", "urgent": "#ff6b7a",
    "green": "#95d3af", "yellow": "#f1d8a5", "magenta": "#c79bf0", "cyan": "#98d3ee"
  },
  "fonts": { "ui": "sans-serif", "uiSize": 11, "mono": "monospace", "monoSize": 11 },
  "bluetooth": { "agent": true }
}
```

- `outputs.main`: the monitor that carries the island, by output name (e.g. `DP-1`) or a part of the
  model name. Empty: the largest monitor.
- `palette.background`: panels, side notches, text on an accent fill.
- `palette.surface`: the bar.
- `palette.selection`: row highlight.
- `palette.muted`: borders.
- `palette.text`: secondary text.
- `palette.textBright`: main text.
- `palette.accent`: accent.
- `palette.urgent`: something down or failed.
- `palette.green`: success.
- `palette.yellow`, `palette.magenta`, `palette.cyan`: not used by the shell yet.
- `fonts.mono`: the island's font.
- `fonts.ui`, `fonts.uiSize`, `fonts.monoSize`: not used by the shell yet.
- `bluetooth.agent`: the shell is BlueZ's pairing agent (codes, devices pairing from their side,
  service requests). `false` for a system that runs its own agent (e.g. blueman); without any
  agent only devices that need no code pair.

Colours take anything Qt reads as a colour (`#rrggbb`, `#aarrggbb`, names like `red`).

The folder `$XDG_CONFIG_HOME/myelin/` (else `~/.config/myelin/`) has to exist when the shell starts
for changes to load on their own; otherwise restart the shell or run
`myelin ipc call settings reload`. The same command picks up a settings file that was replaced
as a symlink (for example by home-manager).

## Develop

```sh
nix develop
quickshell -p shell                        # runs from source, reloads on save
bash nix/qmllint.sh shell $QML_DIRS        # same lint as `nix flake check`
nix build .#plugin                         # the pairing agent's QML module alone
```

`nix develop` builds the plugin and sets `QML_IMPORT_PATH` to it, so `quickshell -p shell` finds
`Myelin.Bluez`; after a change in `plugin/`, leave and re-enter the shell to rebuild it.

## Layout

- `shell/shell.qml`: picks the main monitor, IPC handler
- `shell/island/`: `IslandState` (current mode), `Island` (layer surface, input mask,
  hover), `IslandBody` (the morphing shape), `views/` (one file per state); `SideStrip` is the
  passive notch on the other monitors
- `shell/services/`: backends as singletons with small interfaces; a real backend replaces
  a mock by keeping the file's interface. `Compositor` is the compositor layer, with the
  backends `Niri` and `HyprlandIpc`; `Spectrum` runs cava (with `cava.conf`) for the synth;
  `Bluez` is Bluetooth (the name `Bluetooth` is Quickshell's singleton)
- `shell/widgets/`, `shell/theme/`: shared pieces, colours and sizes
- `plugin/`: the QML module `Myelin.Bluez` (C++), the Bluetooth pairing agent; built by
  `nix/plugin.nix`, used only by `shell/services/Bluez.qml`

Adding a state: a view in `shell/island/views/` (extends `PanelView`), an entry in
`IslandBody.panels` plus the view itself in the drawer, and its name in `IslandState.modes`.

## License

GPL-3.0-only, see `LICENSE`.
