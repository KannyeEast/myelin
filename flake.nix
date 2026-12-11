{
  description = "myelin: a Dynamic-Island-style desktop shell for niri and Hyprland, built with quickshell";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { self, nixpkgs }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
      # The native QML modules (plugin/: pairing agent, logind), and the import
      # dir they land in
      plugin = pkgs: pkgs.callPackage ./nix/plugin.nix { };
      pluginQml = pkgs: "${plugin pkgs}/lib/qt-6/qml";
    in
    {
      packages = forAllSystems (pkgs: {
        default = pkgs.callPackage ./nix/package.nix { myelin-plugin = plugin pkgs; };
        plugin = plugin pkgs;
        # `nix run .#locktest`: the lock screen alone in a nested niri
        locktest = pkgs.callPackage ./nix/locktest.nix {
          myelin = self.packages.${pkgs.stdenv.hostPlatform.system}.default;
        };
        # `nix run .#gallery`: every state rendered to PNGs for the design pass
        gallery = pkgs.callPackage ./nix/gallery.nix {
          myelin = self.packages.${pkgs.stdenv.hostPlatform.system}.default;
        };
      });

      devShells = forAllSystems (pkgs: {
        default = pkgs.mkShell {
          packages = [
            pkgs.quickshell
            pkgs.cava # the synth's spectrum
            pkgs.libqalculate # the launcher's calculator (qalc)
            pkgs.cliphist # clipboard history, with wl-clipboard and wtype (paste)
            pkgs.wl-clipboard
            pkgs.wtype
            pkgs.ddcutil # brightness of external monitors (DDC/CI)
            pkgs.kdePackages.qtdeclarative # qmllint, qmlls, qmlformat
            pkgs.nixfmt
          ];
          # nix/qmllint.sh shell $QML_DIRS
          QML_DIRS = "${pkgs.quickshell}/lib/qt-6/qml ${pkgs.kdePackages.qtdeclarative}/lib/qt-6/qml ${pluginQml pkgs}";
          # `quickshell -p shell` finds Myelin.Bluez and Myelin.Logind (the
          # package's wrapper sets the same)
          QML_IMPORT_PATH = pluginQml pkgs;
          # The wallpaper's image formats (webp, tiff, avif, jxl, heif), as in
          # the package's wrapper; quickshell's own wrapper prefixes its dirs
          QT_PLUGIN_PATH = "${pkgs.kdePackages.qtimageformats}/lib/qt-6/plugins:${pkgs.kdePackages.kimageformats}/lib/qt-6/plugins";
        };
      });

      checks = forAllSystems (pkgs: {
        qmllint =
          pkgs.runCommand "myelin-qmllint" { nativeBuildInputs = [ pkgs.kdePackages.qtdeclarative ]; }
            ''
              bash ${./nix/qmllint.sh} ${./shell} \
                ${pkgs.quickshell}/lib/qt-6/qml \
                ${pkgs.kdePackages.qtdeclarative}/lib/qt-6/qml \
                ${pluginQml pkgs}
              touch $out
            '';
        # The lock-only shell.qml of `nix run .#locktest`, in its config
        qmllint-locktest =
          pkgs.runCommand "myelin-qmllint-locktest"
            { nativeBuildInputs = [ pkgs.kdePackages.qtdeclarative ]; }
            ''
              bash ${./nix/qmllint.sh} ${self.packages.${pkgs.stdenv.hostPlatform.system}.locktest.config} \
                ${pkgs.quickshell}/lib/qt-6/qml \
                ${pkgs.kdePackages.qtdeclarative}/lib/qt-6/qml \
                ${pluginQml pkgs}
              touch $out
            '';
        # The gallery's config (`nix run .#gallery`): the package's shell with
        # the fixture services; a fixture missing a member the views use
        # fails here
        qmllint-gallery =
          pkgs.runCommand "myelin-qmllint-gallery" { nativeBuildInputs = [ pkgs.kdePackages.qtdeclarative ]; }
            ''
              bash ${./nix/qmllint.sh} ${self.packages.${pkgs.stdenv.hostPlatform.system}.gallery.config} \
                ${pkgs.quickshell}/lib/qt-6/qml \
                ${pkgs.kdePackages.qtdeclarative}/lib/qt-6/qml \
                ${pluginQml pkgs}
              touch $out
            '';
      });

      # programs.myelin.enable: the package plus a systemd user service
      nixosModules.default = import ./nix/nixos-module.nix self;

      formatter = forAllSystems (pkgs: pkgs.nixfmt);
    };
}
