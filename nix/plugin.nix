{
  lib,
  stdenv,
  cmake,
  ninja,
  qt6,
}:

# The shell's native QML modules (plugin/): Myelin.Bluez, the BlueZ pairing
# agent, and Myelin.Logind, the logind session's lock requests and sleep.
# Built against the same Qt as nixpkgs' quickshell, which loads them.
stdenv.mkDerivation {
  pname = "myelin-plugin";
  version = lib.fileContents ../VERSION;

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
    description = "myelin's native QML modules: BlueZ pairing agent, logind session";
    license = lib.licenses.gpl3Only;
    platforms = lib.platforms.linux;
  };
}
