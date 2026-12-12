{
  runCommand,
  writeShellApplication,
  fetchzip,
  python3,
  coreutils,
}:

# The island's icons: Lucide (lucide-static from npm), converted by
# nix/icons/gen.py into shell/theme/Icons.qml, one SVG path per icon listed in
# nix/icons/names.txt, plus Lucide's licence as shell/theme/LUCIDE-LICENSE.
# Both files are committed, so `quickshell -p shell`, the lint and the gallery
# need no build step. `nix run .#update-icons` writes them into the repo; the
# flake check icons-current fails when the committed ones differ from
# `generated`.
let
  # The newest release at least two weeks old when it was picked (1.83.0,
  # 2026-11-28; picked 2026-12-12): Lucide publishes every few days
  version = "1.83.0";
  src = fetchzip {
    url = "https://registry.npmjs.org/lucide-static/-/lucide-static-${version}.tgz";
    hash = "sha256-rmf0Ujs3EMrB8BhTSz/kPWPUXfDgcIAYJQjclymeIF0=";
  };

  generated =
    runCommand "myelin-icons-${version}"
      { nativeBuildInputs = [ (python3.withPackages (p: [ p.svgelements ])) ]; }
      ''
        mkdir $out
        python3 ${./icons/gen.py} ${version} ${src}/icons ${./icons/names.txt} $out/Icons.qml
        cp ${src}/LICENSE $out/LUCIDE-LICENSE
      '';
in
writeShellApplication {
  name = "myelin-update-icons";
  passthru = { inherit generated version; };
  runtimeInputs = [ coreutils ];
  text = ''
    if [ ! -e flake.nix ] || [ ! -e shell/theme/Theme.qml ]; then
      echo "Run this in the myelin repo (it writes shell/theme/Icons.qml and LUCIDE-LICENSE)." >&2
      exit 1
    fi
    install -m 644 ${generated}/Icons.qml shell/theme/Icons.qml
    install -m 644 ${generated}/LUCIDE-LICENSE shell/theme/LUCIDE-LICENSE
    echo "Wrote shell/theme/Icons.qml and shell/theme/LUCIDE-LICENSE (Lucide ${version})."
  '';
}
