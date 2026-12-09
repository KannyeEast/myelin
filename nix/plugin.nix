{
  lib,
  stdenv,
  cmake,
  ninja,
  qt6,
}:

# The QML module Myelin.Bluez (plugin/): the shell's BlueZ pairing agent.
# Built against the same Qt as nixpkgs' quickshell, which loads it.
stdenv.mkDerivation {
  pname = "myelin-bluez";
  version = "0.1.0";

  src = ../plugin;

  nativeBuildInputs = [
    cmake
    ninja
  ];

  buildInputs = [
    qt6.qtbase
    qt6.qtdeclarative
  ];

  # A plugin, not an app: quickshell's own wrapper sets up Qt
  dontWrapQtApps = true;

  meta = {
    description = "BlueZ pairing agent for myelin, as a QML module";
    license = lib.licenses.gpl3Only;
    platforms = lib.platforms.linux;
  };
}
