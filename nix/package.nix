{
  lib,
  stdenvNoCC,
  makeWrapper,
  quickshell,
  cava,
  myelin-bluez,
}:

stdenvNoCC.mkDerivation {
  pname = "myelin";
  version = "0.1.0";

  src = ../shell;

  nativeBuildInputs = [ makeWrapper ];

  # `myelin` starts the shell; `myelin ipc call island toggle` talks to it.
  # QS_CONFIG_PATH selects this config for both, so no -p flag is needed.
  # cava feeds the synth (services/Spectrum.qml). QML_IMPORT_PATH finds the
  # pairing agent's QML module (plugin/, used by services/Bluez.qml); Qt reads
  # it, Quickshell adds no import paths of its own.
  installPhase = ''
    runHook preInstall
    mkdir -p $out/share/myelin
    cp -r . $out/share/myelin
    makeWrapper ${lib.getExe' quickshell "quickshell"} $out/bin/myelin \
      --set QS_CONFIG_PATH $out/share/myelin \
      --prefix PATH : ${lib.makeBinPath [ cava ]} \
      --prefix QML_IMPORT_PATH : ${myelin-bluez}/lib/qt-6/qml
    runHook postInstall
  '';

  meta = {
    description = "Dynamic-Island-style desktop shell for niri and Hyprland";
    license = lib.licenses.gpl3Only;
    platforms = lib.platforms.linux;
    mainProgram = "myelin";
  };
}
