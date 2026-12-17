{
  lib,
  runCommand,
  writeShellApplication,
  python3,
  coreutils,
  gnugrep,
  dbus,
  niri,
  myelin,
}:

# `nix run .#gallery`: every view and state of the island, the side strip and
# the lock screen rendered to PNGs for the design pass, with an index.html
# contact sheet, tokens.md (Theme, palette, fonts, layout settings),
# coverage.md (which scenario shows which branch of a view) and a zip.
#
# The gallery shell (nix/gallery/shell.qml) runs the package's views over
# fixture services (nix/gallery/services/, a module's in its gallery/
# folder: same interface, data from nix/gallery/world.json plus a
# scenario's overrides), walks nix/gallery/scenarios.json (its looks
# expanded at build time, nix/gallery/expand.py), grabs each scenario at 2x (QT_SCALE_FACTOR) and quits. It runs in a nested niri (a window in the running session, real
# Wayland and GPU rendering) with its own XDG folders, its own session bus
# and no system bus, so nothing of the real session is read or changed.
# --offscreen renders without Wayland and with the software renderer, for a
# smoke test where there is no session (output stamped "draft", not zipped).
let
  py = python3.withPackages (p: [ p.pillow ]);

  images = runCommand "myelin-gallery-images" { nativeBuildInputs = [ py ]; } ''
    python3 ${./gallery/images.py} $out
  '';

  mkConfig =
    name: flags:
    runCommand name { nativeBuildInputs = [ python3 ]; } ''
      python3 ${./gallery/patch.py} ${flags} ${myelin}/share/myelin $out ${./gallery} ${images}
    '';

  # Linted by the flake check like shell/
  config = mkConfig "myelin-gallery-config" "";
  configOffscreen = mkConfig "myelin-gallery-config-offscreen" "--offscreen";
in
writeShellApplication {
  name = "myelin-gallery";
  passthru = { inherit config configOffscreen images; };
  runtimeInputs = [
    coreutils
    gnugrep
    dbus
    py
  ];
  text = ''
    usage() {
      cat <<'EOF'
    Usage: myelin-gallery [--only NAMES] [--out DIR] [--settings FILE] [--offscreen] [--hold] [--list]

      --only NAMES     one scenario (e.g. bar/default or bar/default@light),
                       every one under a state (e.g. bar/), or a comma list
                       of both (bar/,launcher/keys); no zip
      --out DIR        where the folder and the zip go (default ~/myelin-gallery)
      --settings FILE  render with this settings.json (e.g. your own) instead
                       of the defaults; scenarios still change their keys
      --offscreen      no nested niri: offscreen with the software renderer
                       (a draft for smoke tests, not zipped)
      --hold           start the gallery shell without walking the scenarios:
                       myelin ipc -p <config> --any-display call gallery show <name>
      --list           print the scenario names (looks expanded)
    EOF
    }

    only=""
    out="$HOME/myelin-gallery"
    settings=""
    offscreen=0
    hold=0
    while [ $# -gt 0 ]; do
      case "$1" in
        --only) only="''${2:?--only needs names}"; shift 2 ;;
        --out) out="''${2:?--out needs a folder}"; shift 2 ;;
        --settings) settings="''${2:?--settings needs a file}"; shift 2 ;;
        --offscreen) offscreen=1; shift ;;
        --hold) hold=1; shift ;;
        --list) python3 -c 'import json, sys; print("\n".join(s["name"] for s in json.load(open(sys.argv[1]))["scenarios"]))' ${config}/gallery/scenarios.json; exit 0 ;;
        -h|--help) usage; exit 0 ;;
        *) usage >&2; exit 2 ;;
      esac
    done

    if [ "$offscreen" = 0 ] && [ -z "''${WAYLAND_DISPLAY:-}" ]; then
      echo "Run this inside a Wayland session (the nested niri opens as a window), or use --offscreen." >&2
      exit 1
    fi

    cfg=${config}
    if [ "$offscreen" = 1 ]; then cfg=${configOffscreen}; fi
    myelin=${lib.getExe myelin}
    stamp=$(date +%Y%m%d-%H%M)
    mkdir -p "$out"
    out=$(realpath "$out")
    run=$(mktemp -d "''${XDG_RUNTIME_DIR:-/tmp}/myelin-gallery.XXXXXX")
    mkdir -p "$run/raw" "$run/config/myelin" "$run/state/myelin" "$run/cache" "$run/data"
    if [ -n "$settings" ]; then
      cp "$settings" "$run/config/myelin/settings.json"
    else
      echo '{}' > "$run/config/myelin/settings.json"
    fi
    # The launcher's frecency order and its Recent commands
    cp "$cfg/gallery/launcher-usage.json" "$run/state/myelin/launcher-usage.json"
    cp "$cfg/gallery/launcher-history.json" "$run/state/myelin/launcher-history.json"
    chmod -R u+w "$run"

    # The gallery shell: own XDG folders, own session bus, no system bus, 2x.
    # The values go in as environment (the script is written unexpanded), so
    # nothing passed on the command line becomes shell code
    export GALLERY_RUN="$run" GALLERY_CFG="$cfg" GALLERY_MYELIN="$myelin"
    export GALLERY_ONLY="$only" GALLERY_HOLD="$hold"
    cat > "$run/shell" <<'EOF'
    #!/bin/sh
    exec env \
      XDG_CONFIG_HOME="$GALLERY_RUN/config" XDG_CONFIG_DIRS="$GALLERY_RUN/xdg" XDG_STATE_HOME="$GALLERY_RUN/state" \
      XDG_CACHE_HOME="$GALLERY_RUN/cache" XDG_DATA_HOME="$GALLERY_RUN/data" \
      DBUS_SYSTEM_BUS_ADDRESS=unix:path=/nonexistent \
      QT_SCALE_FACTOR=2 GALLERY_OUT="$GALLERY_RUN" \
      dbus-run-session --config-file="$GALLERY_DBUS_CONF" -- \
      "$GALLERY_MYELIN" -p "$GALLERY_CFG" > "$GALLERY_RUN/shell.log" 2>&1
    EOF
    export GALLERY_DBUS_CONF=${dbus}/share/dbus-1/session.conf
    chmod +x "$run/shell"

    if [ "$offscreen" = 1 ]; then
      echo "Rendering offscreen (draft) in $run"
      QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software "$run/shell" || true
    else
      # The session's own niri when there is one, else nixpkgs'
      niri_bin=$(command -v niri || echo ${lib.getExe niri})
      cat > "$run/niri.kdl" <<EOF
    hotkey-overlay {
        skip-at-startup
    }
    prefer-no-csd
    window-rule {
        open-maximized true
    }
    spawn-at-startup "sh" "-c" "$run/shell; touch $run/exited"
    EOF
      echo "Rendering in a nested niri (a new window; keep the pointer out of it). Logs: $run"
      if [ "$hold" = 1 ]; then
        echo "Hold: show a scenario with"
        echo "  $myelin ipc -p $cfg --any-display call gallery show <name>"
        echo "Close the nested window to end."
      fi
      "$niri_bin" -c "$run/niri.kdl" > "$run/niri.log" 2>&1 &
      niri_pid=$!
      trap 'kill "$niri_pid" 2>/dev/null || true' EXIT
      while [ ! -e "$run/exited" ] && kill -0 "$niri_pid" 2>/dev/null; do
        sleep 1
      done
      kill "$niri_pid" 2>/dev/null || true
    fi

    if [ "$hold" = 1 ]; then exit 0; fi

    # A fixture that drifted from the real interface shows up here
    if [ ! -e "$run/shell.log" ]; then
      echo "The gallery shell never started; niri's log: $run/niri.log" >&2
      exit 1
    fi
    # Also a scenario that opened nothing (a state off) or set a key that
    # doesn't exist (settings warnings: only without --settings, where your
    # own file's warnings aren't the gallery's problem)
    bad='TypeError|ReferenceError|Unable to assign|undefined|island: |gallery: .*(failed|refused|nothing|no scenario|no set)'
    if [ -z "$settings" ]; then bad="$bad|settings: "; fi
    grep -E "$bad" "$run/shell.log" > "$run/bad.log" || true
    # The warnings a scenario logs on purpose (its `warns`) are no errors
    if [ -s "$run/expected-warnings.txt" ]; then
      grep -vF -f "$run/expected-warnings.txt" "$run/bad.log" > "$run/bad.kept" || true
      mv "$run/bad.kept" "$run/bad.log"
    fi
    if [ -s "$run/bad.log" ]; then
      echo "The gallery shell logged errors (all in $run/shell.log):" >&2
      cat "$run/bad.log" >&2
      exit 1
    fi
    if [ ! -e "$run/run.json" ]; then
      echo "The gallery shell ended without finishing; its log: $run/shell.log" >&2
      exit 1
    fi

    name="myelin-gallery-$stamp"
    flags=()
    if [ "$offscreen" = 1 ]; then name="$name-draft"; flags+=(--draft); fi
    if [ -n "$only" ]; then name="$name-partial"; flags+=(--partial); fi
    python3 ${./gallery/finish.py} --run "$run" --out "$out/$name" \
      --scenarios "$cfg/gallery/scenarios.json" --coverage ${./gallery/coverage.json} \
      --zip "$out/$name.zip" "''${flags[@]}"
    rm -rf "''${run:?}/raw"
    echo "Folder: $out/$name (open index.html)"
    if [ -e "$out/$name.zip" ]; then echo "Zip: $out/$name.zip"; fi
  '';
}
