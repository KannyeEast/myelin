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
  dconf,
  kdePackages,
  adwaita-fonts,
  myelin-plugin,
}:

let
  # cliphist's store drops anything over 5 MB without a word, so most
  # screenshots of a big monitor were lost. The clipboard keeps up to 16 MiB;
  # shell/services/clipboard.sh reads at most that much and stores a bigger
  # image as a placeholder row (its `cap`; keep the two equal). nixpkgs'
  # own postPatch stays.
  cliphist16 = cliphist.overrideAttrs (old: {
    postPatch = (old.postPatch or "") + ''
      substituteInPlace cliphist.go --replace-fail '5*1e6' '16*1024*1024'
    '';
  });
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
  # cava feeds the synth (services/Spectrum.qml), qalc the launcher's
  # calculator (services/Calculator.qml); cliphist (with a 16 MiB store
  # limit, see cliphist16), wl-clipboard (wl-paste, wl-copy) and wtype keep
  # and paste the clipboard history
  # (services/Clipboard.qml), whose helper script (services/clipboard.sh)
  # also needs coreutils and grep (coreutils' timeout limits its check of
  # copied paths; coreutils' env and sleep also run the
  # launcher's launch watcher, services/Launch.qml). ddcutil sets external monitors' brightness
  # over DDC/CI (services/Brightness.qml; the built-in panel goes through
  # the system's busctl, which has to match the running logind). dconf reads
  # and watches GNOME's style and accent colour (services/GnomeTheme.qml). All
  # of them run from the shell itself, so they come with the package. The wallpaper (services/Wallpapers.qml,
  # wallpaper/) reads webp and tiff through qtimageformats' Qt image plugins
  # and avif, jxl and heif through kimageformats' (both built against the
  # same qtbase as quickshell); without them those files fail to load.
  # QML_IMPORT_PATH finds the shell's native QML modules (plugin/: the
  # pairing agent used by services/Bluez.qml, the logind session used by
  # services/Lock.qml); Qt reads it, Quickshell adds no import paths of its
  # own.
  #
  # The island's default fonts (fonts.ui "Adwaita Sans", fonts.mono "Adwaita
  # Mono") come with the package and are found by the shell only: the
  # wrapper points FONTCONFIG_FILE at etc/fonts/fonts.conf, which includes the
  # system's /etc/fonts/fonts.conf (the user's fonts and settings) and adds
  # adwaita-fonts' folder. Not a QML FontLoader: that registers only the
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
      <dir>${adwaita-fonts}/share/fonts</dir>
      <cachedir prefix="xdg">fontconfig</cachedir>
    </fontconfig>
    EOF
    makeWrapper ${lib.getExe' quickshell "quickshell"} $out/bin/myelin \
      --run 'export MYELIN_ORIG=1; for v in QT_PLUGIN_PATH NIXPKGS_QT6_QML_IMPORT_PATH QML_IMPORT_PATH XDG_DATA_DIRS PATH FONTCONFIG_FILE; do if [ -n "''${!v+set}" ]; then export "MYELIN_ORIG_$v=''${!v}"; fi; done' \
      --set QS_CONFIG_PATH $out/share/myelin \
      --set FONTCONFIG_FILE $out/etc/fonts/fonts.conf \
      --prefix PATH : ${
        lib.makeBinPath [
          cava
          libqalculate
          cliphist16
          wl-clipboard
          wtype
          coreutils
          gnugrep
          ddcutil
          dconf
        ]
      } \
      --prefix QT_PLUGIN_PATH : ${kdePackages.qtimageformats}/lib/qt-6/plugins \
      --prefix QT_PLUGIN_PATH : ${kdePackages.kimageformats}/lib/qt-6/plugins \
      --prefix QML_IMPORT_PATH : ${myelin-plugin}/lib/qt-6/qml
    runHook postInstall
  '';

  # The devShell uses the same patched cliphist
  passthru = { inherit cliphist16; };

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
