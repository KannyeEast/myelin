{
  lib,
  runCommand,
  writeShellApplication,
  coreutils,
  niri,
  myelin,
}:

# `nix run .#locktest`: the lock screen alone (nix/locktest/shell.qml) in a
# nested niri, a window inside the running session, so a broken lock can't
# lock the owner out. Lock, type, hot-reload and kill the test shell from the
# menu in the terminal. The test shell gets no system bus: logind's
# LockedHint, Lock signals and sleep delay of the real session stay untouched.
let
  # The package's shell with the lock-only shell.qml
  config = runCommand "myelin-locktest-config" { } ''
    mkdir -p $out
    cp -r ${myelin}/share/myelin/. $out/
    chmod -R u+w $out
    cp ${./locktest/shell.qml} $out/shell.qml
  '';
in
writeShellApplication {
  name = "myelin-locktest";
  # Linted by the flake check like shell/
  passthru = { inherit config; };
  runtimeInputs = [ coreutils ];
  # The session's own niri when there is one (the version under test), else
  # nixpkgs'
  text = ''
    niri_bin=$(command -v niri || echo ${lib.getExe niri})
    if [ -z "''${WAYLAND_DISPLAY:-}" ]; then
      echo "Run this inside a Wayland session: the nested niri opens as a window." >&2
      exit 1
    fi
    dir=$(mktemp -d "''${XDG_RUNTIME_DIR:-/tmp}/myelin-locktest.XXXXXX")
    cfg=${config}
    myelin=${lib.getExe myelin}

    # Runs in the nested niri (its WAYLAND_DISPLAY and NIRI_SOCKET), with no
    # system bus; remembers that environment for a restart from the menu
    cat > "$dir/shell" <<EOF
    #!/bin/sh
    [ -f "$dir/env" ] || printf 'export WAYLAND_DISPLAY=%s NIRI_SOCKET=%s\n' "\$WAYLAND_DISPLAY" "\$NIRI_SOCKET" > "$dir/env"
    echo \$\$ > "$dir/pid"
    exec env DBUS_SYSTEM_BUS_ADDRESS=unix:path=/nonexistent "$myelin" -p "$cfg" > "$dir/shell.log" 2>&1
    EOF
    chmod +x "$dir/shell"

    # MYELIN_LOCKTEST_XKB: the keyboard layout (e.g. "de"), when niri's
    # default (localectl's) isn't yours; needed for a dead-key test; two
    # ("us,de") for the layout in the field
    layout=""
    if [ -n "''${MYELIN_LOCKTEST_XKB:-}" ]; then layout="layout \"$MYELIN_LOCKTEST_XKB\""; fi
    cat > "$dir/niri.kdl" <<EOF
    input {
        keyboard {
            xkb {
                $layout
            }
        }
    }
    hotkey-overlay {
        skip-at-startup
    }
    spawn-at-startup "$dir/shell"
    EOF

    # --any-display: the test shell runs on the nested niri's display, this
    # script on the session's, and quickshell matches instances by display
    ipc() { "$myelin" ipc -p "$cfg" --any-display call locktest "$@"; }
    state() { ipc state 2>/dev/null || echo "(test shell not answering)"; }
    wait_up() {
      for _ in $(seq 50); do
        if ipc state >/dev/null 2>&1; then return 0; fi
        sleep 0.2
      done
      echo "The test shell didn't start; its log: $dir/shell.log"
      return 1
    }

    "$niri_bin" -c "$dir/niri.kdl" > "$dir/niri.log" 2>&1 &
    niri_pid=$!
    cleanup() {
      kill "$niri_pid" 2>/dev/null || true
      echo "Logs kept in $dir (niri.log, shell.log)"
    }
    trap cleanup EXIT

    echo "Nested niri started (a new window). Logs: $dir"
    wait_up || exit 1
    ipc lock
    cat <<'EOF'

    The nested window is locked (the clock at rest). Click into it, then:
      1. a key: the prompt comes up with that key already typed
      2. Caps Lock on: a glyph in the field and "Caps Lock is on" under it
      3. type a wrong password + Enter: the field shakes, "Wrong password"
      4. type a password with a dead-key or compose character + Enter on a
         test account, or your own password: the field fills with the
         accent, then the lock fades out to an empty desktop, with no frame
         of the desktop before the fade
      With MYELIN_LOCKTEST_XKB=us,de the field shows the layout (US), and
      Tab switches it (DE).

    Keys here:
      l  lock again
      r  hot reload the test shell while locked: it must stay locked (no
         unlock, no red screen), then still take the password
      k  kill -9 the test shell while locked: niri shows its red screen;
         the test shell starts again and locks: the red screen must go and
         the password must unlock
      s  state
      q  quit (closes the nested niri)
    EOF
    while kill -0 "$niri_pid" 2>/dev/null; do
      read -r -n 1 -p "> " key || break
      echo
      case "$key" in
        l) ipc lock; sleep 0.5; state ;;
        r) ipc reload || true; sleep 1.5; state ;;
        k)
          kill -9 "$(cat "$dir/pid")" 2>/dev/null || true
          echo "Killed. The nested window should be red now; starting again in 3 s."
          sleep 3
          (
            # shellcheck disable=SC1091
            . "$dir/env"
            "$dir/shell" < /dev/null &
          )
          wait_up && ipc lock
          sleep 0.5
          state
          ;;
        s) state ;;
        q) break ;;
        *) ;;
      esac
    done
  '';
}
