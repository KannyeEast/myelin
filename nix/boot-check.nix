# A boot of a build of the package, as the flake checks modules-* run it:
# the package's quickshell (its launcher, with the tools on PATH and the
# native QML modules) starts the installed shell offscreen with the software
# renderer, its PanelWindows made FloatingWindows
# (nix/boot-check/offscreen.py), the user's settings file only when one is
# given, no D-Bus and no Wayland. Once the config is loaded and the IPC
# answers, each IPC call must give its fixed answer; then the shell is
# stopped. Fails on a log line with TypeError, ReferenceError, "island: " (a
# registry or view problem), "settings: " (a settings problem) or "will not
# be used" (an IPC target declared twice). Runs in the build sandbox.
{
  pkgs,
  # The check's name
  name,
  # The build of the package to boot
  myelin,
  # The IPC targets `ipc show` must list (any order)
  targets,
  # Calls and their answers: { call = [ "<target>" "<function>" args... ]; answer = "..."; }
  # (an answer's tabs written as "|")
  calls,
  # How many files of the shell have a PanelWindow (nix/boot-check/offscreen.py)
  windowFiles ? 6,
  # The user's settings file as a Nix attribute set, or null for none
  settings ? null,
}:

let
  inherit (pkgs) lib;
  myelinExe = lib.getExe myelin;
  settingsFile = (pkgs.formats.json { }).generate "myelin-boot-settings.json" settings;
  expected = pkgs.writeText "myelin-boot-expected" (
    lib.concatMapStrings (c: "${lib.concatStringsSep " " c.call}\n${c.answer}\n") calls
    + "targets\n${lib.concatStringsSep " " (lib.sort lib.lessThan targets)}\n"
  );
in
pkgs.runCommand name { nativeBuildInputs = [ pkgs.python3 ]; } ''
  # Every folder quickshell or the shell touches lives in the build's TMPDIR
  # (XDG_RUNTIME_DIR short: the IPC socket's path has at most 108 bytes)
  export HOME=$TMPDIR/home XDG_CONFIG_HOME=$TMPDIR/config XDG_CONFIG_DIRS=$TMPDIR/xdg \
    XDG_STATE_HOME=$TMPDIR/state XDG_CACHE_HOME=$TMPDIR/cache XDG_DATA_HOME=$TMPDIR/data \
    XDG_RUNTIME_DIR=$TMPDIR/r QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software LC_ALL=C.UTF-8 \
    NO_COLOR=1 DBUS_SYSTEM_BUS_ADDRESS=unix:path=/nonexistent \
    DBUS_SESSION_BUS_ADDRESS=unix:path=/nonexistent
  mkdir -p "$HOME" "$XDG_CONFIG_HOME" "$XDG_CONFIG_DIRS" "$XDG_STATE_HOME" "$XDG_CACHE_HOME" \
    "$XDG_DATA_HOME" "$XDG_RUNTIME_DIR"
  chmod 700 "$XDG_RUNTIME_DIR"
  ${lib.optionalString (settings != null) ''
    mkdir -p "$XDG_CONFIG_HOME/myelin"
    cp ${settingsFile} "$XDG_CONFIG_HOME/myelin/settings.json"
  ''}
  python3 ${./boot-check/offscreen.py} ${myelin}/share/myelin cfg ${toString windowFiles}

  ${myelinExe} -p "$PWD/cfg" > boot.log 2>&1 &
  pid=$!
  ipc() { ${myelinExe} ipc -p "$PWD/cfg" "$@" 2> /dev/null; }
  # The shell's log, then why it failed (the last lines Nix shows)
  fail() {
    echo "myelin: the shell's log:" >&2
    cat boot.log >&2
    echo "myelin: the boot check failed: $1" >&2
    [ ! -s why ] || cat why >&2
    kill "$pid" 2> /dev/null || true
    exit 1
  }
  # Waits up to 60 s (every 0.25 s) for a command to succeed
  waitFor() {
    i=0
    until "$@"; do
      kill -0 "$pid" 2> /dev/null || fail "the shell quit"
      i=$((i + 1))
      [ "$i" -lt 240 ] || fail "timed out waiting for: $*"
      sleep 0.25
    done
  }
  waitFor grep -q 'Configuration Loaded' boot.log
  waitFor ipc call island mode > /dev/null
  # Warnings deferred past the load (Qt.callLater) come in this second
  sleep 1

  : > got
  ${lib.concatMapStrings (c: ''
    echo ${lib.escapeShellArgs c.call} >> got
    ipc call ${lib.escapeShellArgs c.call} | tr '\t' '|' >> got
  '') calls}
  echo targets >> got
  ipc show | sed -n 's/^target \([^ ]*\).*/\1/p' | sort | tr '\n' ' ' | sed 's/ $//' >> got
  echo >> got
  kill -0 "$pid" 2> /dev/null || fail "the shell quit"
  kill "$pid"
  wait "$pid" || true

  if ! diff -u ${expected} got > why; then
    fail "the IPC answers differ (- expected, + got):"
  fi
  if grep -E 'TypeError|ReferenceError| island: | settings: |will not be used' boot.log > why; then
    fail "the log has problems:"
  fi
  cp boot.log $out
''
