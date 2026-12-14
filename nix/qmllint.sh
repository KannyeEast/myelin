#!/usr/bin/env bash
# Lint the config the way quickshell resolves it: every directory under the
# config root is the module `qs.<dir>`, and files with `pragma Singleton` are
# singletons. Builds that module tree with qmldir files in a temp dir and runs
# qmllint on it.
#
# Usage: qmllint.sh <config dir> <qml import dir>...
set -euo pipefail

src=$(realpath "$1")
shift
imports=()
for dir in "$@"; do imports+=(-I "$dir"); done
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

cp -r "$src" "$tmp/qs"
chmod -R u+w "$tmp/qs"

find "$tmp/qs" -type d | while read -r dir; do
  rel=${dir#"$tmp/"}
  {
    echo "module ${rel//\//.}"
    for f in "$dir"/*.qml; do
      [ -e "$f" ] || continue
      name=$(basename "$f" .qml)
      if grep -q '^pragma Singleton' "$f"; then
        echo "singleton $name 1.0 $name.qml"
      else
        echo "$name 1.0 $name.qml"
      fi
    done
  } > "$dir/qmldir"
done

# Absolute paths: with relative ones qmllint misses the qmldir singletons.
# Output is mapped back to paths in the repo. A module's gallery fixtures
# (modules/<name>/gallery/) are left out: they need the gallery's services,
# and the gallery's config, which has them in place, is linted too.
mapfile -t files < <(find "$tmp/qs" -name '*.qml' -not -path "$tmp/qs/modules/*/gallery/*" | sort)
qmllint --max-warnings 0 -I "$tmp" "${imports[@]}" "${files[@]}" 2>&1 | sed "s|$tmp/qs/|shell/|g"
