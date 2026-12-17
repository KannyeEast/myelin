{
  lib,
  stdenv,
  cmake,
  ninja,
  pkg-config,
  qt6,
  wayland,
  libxkbcommon,
}:

# The shell's native QML modules (plugin/): Myelin.Bluez, the BlueZ pairing
# agent, Myelin.Logind, the logind session's lock requests and sleep, and
# Myelin.Keyboard, Caps Lock from the seat's keyboard.
# Built against the same Qt as nixpkgs' quickshell, which loads them.
stdenv.mkDerivation {
  pname = "myelin-plugin";
  version = lib.fileContents ../VERSION;

  src = ../plugin;

  nativeBuildInputs = [
    cmake
    ninja
    pkg-config
  ];

  buildInputs = [
    qt6.qtbase
    qt6.qtdeclarative
    wayland
    libxkbcommon
  ];

  # A plugin, not an app: quickshell's own wrapper sets up Qt
  dontWrapQtApps = true;

  meta = {
    description = "myelin's native QML modules: BlueZ pairing agent, logind session, Caps Lock";
    license = lib.licenses.gpl3Only;
    platforms = lib.platforms.linux;
  };
}
