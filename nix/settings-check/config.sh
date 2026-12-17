#!/bin/sh
# config.sh <shell dir> <out dir>: the light config the settings checks run
# (nix/settings-check.nix, docs.py): services/Settings.qml, the registry
# (registry/, generated/Modules.qml) and each module's manifest
# (modules/*/Module.qml) of <shell dir> (the repo's shell/ or a package's
# share/myelin), nothing else. Qt compiles every singleton of a folder it
# imports, so no other service comes along; of generated/ only the module
# list, so the module panels' views, the modules' bar parts and their
# Main.qml (generated/Panels.qml, PartViews.qml, Mains.qml) never compile here. The caller puts its
# own shell.qml in <out dir>.
set -eu
src=$1
out=$2
mkdir -p "$out/services" "$out/generated"
cp "$src/services/Settings.qml" "$out/services/"
cp -r "$src/registry" "$out/"
cp "$src/generated/Modules.qml" "$out/generated/"
for m in "$src"/modules/*/Module.qml; do
  [ -e "$m" ] || continue
  name=$(basename "$(dirname "$m")")
  mkdir -p "$out/modules/$name"
  cp "$m" "$out/modules/$name/"
done
# Copies out of the Nix store are read-only
chmod -R u+w "$out"
