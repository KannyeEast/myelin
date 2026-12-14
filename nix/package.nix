{
  lib,
  pkgs,
  stdenvNoCC,
  cmake,
  ninja,
  python3,
  xkeyboard-config,
  quickshell,
  myelin-plugin,
}:

let
  # The dependency table (packaging/deps.json) as packages
  deps = import ./deps.nix pkgs;
  # The package's summary and homepage, as the other distros' packages
  # have them (packaging/deps.json)
  about = (lib.importJSON ../packaging/deps.json).package;
in

# The install every distro gets (the top-level CMakeLists.txt), with the
# native QML modules built apart (nix/plugin.nix, also the flake's `plugin`)
# and the rest taken from nixpkgs in place: the launcher (packaging/myelin.in)
# runs nixpkgs' quickshell; the tools the shell runs itself, its Qt image
# plugins (built against the same qtbase as quickshell) and its fonts come
# from the dependency table (packaging/deps.json, which says what each is
# for; nix/deps.nix): the tools on the launcher's PATH, the plugins on
# QT_PLUGIN_PATH, the fonts' folders in share/myelin/fonts.conf. Tools that
# must match the running system (the table's source "system") stay the
# system's.
stdenvNoCC.mkDerivation {
  pname = "myelin";
  version = lib.fileContents ../VERSION;

  # What the build reads, so an edit elsewhere (README, tests) rebuilds
  # nothing
  src = lib.fileset.toSource {
    root = ../.;
    fileset = lib.fileset.unions [
      ../CMakeLists.txt
      ../VERSION
      ../LICENSE
      ../shell
      ../plugin
      ../packaging/deps.json
      ../packaging/deps.py
      ../packaging/myelin.in
      ../packaging/myelin.service.in
      ../packaging/fonts.conf.in
      ../packaging/fonts
      ./modules/gen.py
      ./modules/coupled.txt
      ./xkb-layouts.py
    ];
  };

  nativeBuildInputs = [
    cmake
    ninja
    python3
  ];

  cmakeFlags = [
    (lib.cmakeBool "MYELIN_PLUGIN" false)
    (lib.cmakeFeature "MYELIN_QML_DIR" "${myelin-plugin}/lib/qt-6/qml")
    (lib.cmakeFeature "QUICKSHELL" (lib.getExe' quickshell "quickshell"))
    (lib.cmakeFeature "MYELIN_PATH" (lib.makeBinPath deps.path))
    # The table's Qt plugin packages in reverse order: kimageformats' readers
    # ahead of qtimageformats' where both read a format (tga)
    (lib.cmakeFeature "MYELIN_QT_PLUGIN_PATH" (
      lib.concatMapStringsSep ":" (p: "${p}/lib/qt-6/plugins") (lib.reverseList deps.qtPlugins)
    ))
    (lib.cmakeFeature "MYELIN_FONTS_DIR" (
      lib.concatMapStringsSep ";" (f: "${f}/share/fonts") deps.fonts
    ))
    (lib.cmakeBool "MYELIN_FONTS_COPY" false)
    (lib.cmakeFeature "XKB_RULES_DIR" "${xkeyboard-config}/share/X11/xkb/rules")
  ];

  meta = {
    description = about.summary;
    homepage = about.homepage;
    # The shell's code; the Lucide icons in theme/Icons.qml (ISC, the ones
    # from Feather MIT: theme/LUCIDE-LICENSE)
    license = with lib.licenses; [
      gpl3Only
      isc
      mit
    ];
    platforms = lib.platforms.linux;
    mainProgram = "myelin";
  };
}
