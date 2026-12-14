# The settings file the Nix modules write (programs.myelin.settings), checked
# at build time by myelin's own Settings.qml: the package's quickshell runs
# offscreen with only that singleton, the registry it reads its rules from
# (registry/, generated/ and each module's manifest, modules/*/Module.qml:
# Qt compiles every singleton of a folder it imports, so no module's services
# come along) and nix/settings-check/shell.qml, which writes
# Settings.problems() of the file. An unknown key or a bad value fails
# the build with the problems listed; the output is the checked JSON file.
# Runs in the build sandbox: no display, no D-Bus, no network.
{
  pkgs,
  # The package whose services/Settings.qml (with its registry) and
  # quickshell check the file
  myelin,
  # The settings as a Nix attribute set (the keys of settings.json)
  settings,
}:

let
  json = (pkgs.formats.json { }).generate "myelin-settings-unchecked.json" settings;
in
pkgs.runCommand "myelin-settings.json" { } ''
  # Every folder quickshell or the shell touches lives in the build's TMPDIR;
  # XDG_CONFIG_DIRS is an empty folder, so no system file joins in
  export HOME=$TMPDIR/home XDG_CONFIG_HOME=$TMPDIR/config XDG_CONFIG_DIRS=$TMPDIR/xdg \
    XDG_STATE_HOME=$TMPDIR/state XDG_CACHE_HOME=$TMPDIR/cache XDG_DATA_HOME=$TMPDIR/data \
    XDG_RUNTIME_DIR=$TMPDIR/run QT_QPA_PLATFORM=offscreen LC_ALL=C.UTF-8 \
    MYELIN_SETTINGS_CHECK=${json} MYELIN_SETTINGS_RESULT=$TMPDIR/problems
  mkdir -p "$HOME" "$XDG_CONFIG_HOME" "$XDG_CONFIG_DIRS" "$XDG_STATE_HOME" "$XDG_CACHE_HOME" \
    "$XDG_DATA_HOME" "$XDG_RUNTIME_DIR" cfg/services
  chmod 700 "$XDG_RUNTIME_DIR"
  cp ${myelin}/share/myelin/services/Settings.qml cfg/services/
  cp -r ${myelin}/share/myelin/registry ${myelin}/share/myelin/generated cfg/
  for m in ${myelin}/share/myelin/modules/*/Module.qml; do
    [ -e "$m" ] || continue
    name=$(basename "$(dirname "$m")")
    mkdir -p "cfg/modules/$name"
    cp "$m" "cfg/modules/$name/"
  done
  cp ${./settings-check/shell.qml} cfg/shell.qml

  status=0
  timeout 60 ${pkgs.lib.getExe myelin} -p "$PWD/cfg" > check.log 2>&1 || status=$?
  if [ "$(head -n 1 "$MYELIN_SETTINGS_RESULT" 2>/dev/null)" != checked ]; then
    echo "myelin: the settings check did not run (exit $status):" >&2
    cat check.log >&2
    exit 1
  fi
  if [ "$(wc -l < "$MYELIN_SETTINGS_RESULT")" -gt 1 ]; then
    echo "myelin: programs.myelin.settings has problems:" >&2
    tail -n +2 "$MYELIN_SETTINGS_RESULT" | sed 's/^/  /' >&2
    exit 1
  fi
  cp ${json} $out
''
