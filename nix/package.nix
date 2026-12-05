{
  lib,
  stdenvNoCC,
  makeWrapper,
  quickshell,
  cava,
}:

stdenvNoCC.mkDerivation {
  pname = "myelin";
  version = "0.1.0";

  src = ../shell;

  nativeBuildInputs = [ makeWrapper ];

  # `myelin` starts the shell; `myelin ipc call island toggle` talks to it.
  # QS_CONFIG_PATH selects this config for both, so no -p flag is needed.
  # cava feeds the synth (services/Spectrum.qml).
  installPhase = ''
    runHook preInstall
    mkdir -p $out/share/myelin
    cp -r . $out/share/myelin
    makeWrapper ${lib.getExe' quickshell "quickshell"} $out/bin/myelin \
      --set QS_CONFIG_PATH $out/share/myelin \
      --prefix PATH : ${lib.makeBinPath [ cava ]}
    runHook postInstall
  '';

  meta = {
    description = "Dynamic-Island-style desktop shell for niri and Hyprland";
    license = lib.licenses.gpl3Only;
    platforms = lib.platforms.linux;
    mainProgram = "myelin";
  };
}
