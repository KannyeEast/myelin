{
  lib,
  pkgs,
  stdenvNoCC,
  makeWrapper,
  python3,
  xkeyboard-config,
  quickshell,
  myelin-plugin,
}:

let
  # The dependency table (packaging/deps.json) as packages
  deps = import ./deps.nix pkgs;
in

stdenvNoCC.mkDerivation {
  pname = "myelin";
  version = "0.1.0";

  src = ../shell;

  nativeBuildInputs = [
    makeWrapper
    python3
  ];

  # `myelin` starts the shell; `myelin ipc call island toggle` talks to it.
  # QS_CONFIG_PATH selects this config for both, so no -p flag is needed.
  # The tools the shell runs itself, its Qt image plugins (built against the
  # same qtbase as quickshell) and its fonts come from the dependency table
  # (packaging/deps.json, which says what each is for; nix/deps.nix): the
  # tools on the wrapper's PATH, the plugins on QT_PLUGIN_PATH. Tools that
  # must match the running system (the table's source "system") stay the
  # system's.
  # QML_IMPORT_PATH finds the shell's native QML modules (plugin/: the
  # pairing agent used by services/Bluez.qml, the logind session used by
  # services/Lock.qml); Qt reads it, Quickshell adds no import paths of its
  # own.
  #
  # The island's default fonts (fonts.ui "Adwaita Sans", fonts.mono "Adwaita
  # Mono") come with the package and are found by the shell only: the
  # wrapper points FONTCONFIG_FILE at etc/fonts/fonts.conf, which includes the
  # system's /etc/fonts/fonts.conf (the user's fonts and settings) and adds
  # the bundled fonts' folders. Not a QML FontLoader: that registers only the
  # first face of a font file, and Adwaita Sans is a variable font whose
  # bold and semibold are named instances in the same file (they would be
  # faked by smearing the regular). A session that sets its own
  # FONTCONFIG_FILE loses it inside the shell.
  #
  # The first line saves the variables this wrapper and Quickshell's own one
  # (which runs after it) prefix or set, as MYELIN_ORIG_<name>, set only where
  # the variable was set (so unset and empty stay apart), plus MYELIN_ORIG=1.
  # Apps the launcher starts get them back (services/Launch.qml); otherwise
  # they would inherit the shell's Qt plugin and QML paths, and a Qt app
  # could load plugins of another Qt build.
  installPhase = ''
    runHook preInstall
    mkdir -p $out/share/myelin
    cp -r . $out/share/myelin
    # The generated files, written afresh (a stale commit can't ship): the
    # module list, the module panels' views and the modules' Main.qml
    # (nix/modules/gen.py, which also refuses a module that breaks its rules)
    # and the commands the shell checks at start (packaging/deps.py)
    python3 ${./modules}/gen.py --deps ${../packaging/deps.json} $out/share/myelin
    python3 ${../packaging/deps.py} --deps ${../packaging/deps.json} \
      --qml $out/share/myelin/generated/Deps.qml
    # The keyboard layouts' short names ("English (US)" -> "en") for
    # services/Xkb.qml, from xkeyboard-config's rules (nix/xkb-layouts.py);
    # python3 only runs here, at build time
    python3 ${./xkb-layouts.py} $out/share/myelin/services/xkb-layouts.json \
      ${xkeyboard-config}/share/X11/xkb/rules/evdev.xml \
      ${xkeyboard-config}/share/X11/xkb/rules/evdev.extras.xml
    mkdir -p $out/etc/fonts
    cat > $out/etc/fonts/fonts.conf <<EOF
    <?xml version="1.0"?>
    <!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
    <fontconfig>
      <include ignore_missing="yes">/etc/fonts/fonts.conf</include>
    ${lib.concatMapStringsSep "\n" (f: "  <dir>${f}/share/fonts</dir>") deps.fonts}
      <cachedir prefix="xdg">fontconfig</cachedir>
    </fontconfig>
    EOF
    makeWrapper ${lib.getExe' quickshell "quickshell"} $out/bin/myelin \
      --run 'export MYELIN_ORIG=1; for v in QT_PLUGIN_PATH NIXPKGS_QT6_QML_IMPORT_PATH QML_IMPORT_PATH XDG_DATA_DIRS PATH FONTCONFIG_FILE; do if [ -n "''${!v+set}" ]; then export "MYELIN_ORIG_$v=''${!v}"; fi; done' \
      --set QS_CONFIG_PATH $out/share/myelin \
      --set FONTCONFIG_FILE $out/etc/fonts/fonts.conf \
      --prefix PATH : ${lib.makeBinPath deps.path} \
      ${lib.concatMapStrings (p: "--prefix QT_PLUGIN_PATH : ${p}/lib/qt-6/plugins ") deps.qtPlugins}\
      --prefix QML_IMPORT_PATH : ${myelin-plugin}/lib/qt-6/qml
    runHook postInstall
  '';

  meta = {
    description = "Dynamic-Island-style desktop shell for niri and Hyprland";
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
