# The dependency table (packaging/deps.json) as nixpkgs packages, for the
# package, the devShell and the NixOS module. Each entry's packages.nix is an
# attribute path in pkgs; the lists keep the table's order.
pkgs:

let
  table = (builtins.fromJSON (builtins.readFile ../packaging/deps.json)).deps;
  pkg = d: pkgs.lib.getAttrFromPath (pkgs.lib.splitString "." d.packages.nix) pkgs;
  pick = keep: map pkg (builtins.filter keep table);
in
{
  # Commands the shell runs that come with it: on its launcher's PATH
  path = pick (d: d.kind == "tool" && d.source == "package");
  # Qt plugins (their lib/qt-6/plugins on QT_PLUGIN_PATH)
  qtPlugins = pick (d: d.kind == "qt-plugin");
  # Fonts the package bundles for the shell only (its own fonts.conf)
  fonts = pick (d: d.kind == "font" && (d.bundled or false));
  # Commands for the session and the programs the shell starts: installed
  # system-wide by the NixOS module
  session = pick (d: d.kind == "tool" && d.source == "session");
}
