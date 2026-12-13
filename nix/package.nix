{
  lib,
  stdenvNoCC,
  makeWrapper,
  python3,
  xkeyboard-config,
  quickshell,
  cava,
  libqalculate,
  cliphist,
  wl-clipboard,
  wtype,
  coreutils,
  gnugrep,
  ddcutil,
  kdePackages,
  myelin-plugin,
}:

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
  # cava feeds the synth (services/Spectrum.qml), qalc the launcher's
  # calculator (services/Calculator.qml); cliphist, wl-clipboard (wl-paste,
  # wl-copy) and wtype keep and paste the clipboard history
  # (services/Clipboard.qml), whose helper script (services/clipboard.sh)
  # also needs coreutils and grep. ddcutil sets external monitors' brightness
  # over DDC/CI (services/Brightness.qml; the built-in panel goes through
  # the system's busctl, which has to match the running logind). All of them
  # run from the shell itself, so they come with the package. The wallpaper (services/Wallpapers.qml,
  # wallpaper/) reads webp and tiff through qtimageformats' Qt image plugins
  # and avif, jxl and heif through kimageformats' (both built against the
  # same qtbase as quickshell); without them those files fail to load.
  # QML_IMPORT_PATH finds the shell's native QML modules (plugin/: the
  # pairing agent used by services/Bluez.qml, the logind session used by
  # services/Lock.qml); Qt reads it, Quickshell adds no import paths of its
  # own.
  #
  # The first line saves the variables this wrapper and Quickshell's own one
  # (which runs after it) prefix, as MYELIN_ORIG_<name>, set only where the
  # variable was set (so unset and empty stay apart), plus MYELIN_ORIG=1.
  # Apps the launcher starts get them back (services/Launch.qml); otherwise
  # they would inherit the shell's Qt plugin and QML paths, and a Qt app
  # could load plugins of another Qt build.
  installPhase = ''
    runHook preInstall
    mkdir -p $out/share/myelin
    cp -r . $out/share/myelin
    # The keyboard layouts' short names ("English (US)" -> "en") for
    # services/Xkb.qml, from xkeyboard-config's rules (nix/xkb-layouts.py);
    # python3 only runs here, at build time
    python3 ${./xkb-layouts.py} $out/share/myelin/services/xkb-layouts.json \
      ${xkeyboard-config}/share/X11/xkb/rules/evdev.xml \
      ${xkeyboard-config}/share/X11/xkb/rules/evdev.extras.xml
    makeWrapper ${lib.getExe' quickshell "quickshell"} $out/bin/myelin \
      --run 'export MYELIN_ORIG=1; for v in QT_PLUGIN_PATH NIXPKGS_QT6_QML_IMPORT_PATH QML_IMPORT_PATH XDG_DATA_DIRS PATH; do if [ -n "''${!v+set}" ]; then export "MYELIN_ORIG_$v=''${!v}"; fi; done' \
      --set QS_CONFIG_PATH $out/share/myelin \
      --prefix PATH : ${
        lib.makeBinPath [
          cava
          libqalculate
          cliphist
          wl-clipboard
          wtype
          coreutils
          gnugrep
          ddcutil
        ]
      } \
      --prefix QT_PLUGIN_PATH : ${kdePackages.qtimageformats}/lib/qt-6/plugins \
      --prefix QT_PLUGIN_PATH : ${kdePackages.kimageformats}/lib/qt-6/plugins \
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
