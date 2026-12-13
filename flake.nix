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
      # programs.myelin.settings checked by the package's own settings check
      # (nix/settings-check.nix), as the modules do
      checkSettings =
        pkgs: settings:
        import ./nix/settings-check.nix {
          inherit pkgs settings;
          myelin = self.packages.${pkgs.stdenv.hostPlatform.system}.default;
        };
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
        # `nix run .#update-icons` in the repo: regenerates shell/theme/Icons.qml
        # and LUCIDE-LICENSE from nix/icons/names.txt (nix/icons.nix)
        update-icons = pkgs.callPackage ./nix/icons.nix { };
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
            pkgs.dconf # GNOME's style and accent (theme.source "gnome")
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
        # The committed Icons.qml and LUCIDE-LICENSE are what nix/icons.nix
        # generates (names.txt or the Lucide version changed without a
        # `nix run .#update-icons`)
        icons-current =
          let
            generated = self.packages.${pkgs.stdenv.hostPlatform.system}.update-icons.generated;
          in
          pkgs.runCommand "myelin-icons-current" { nativeBuildInputs = [ pkgs.diffutils ]; } ''
            if ! diff -u ${./shell/theme/Icons.qml} ${generated}/Icons.qml \
              || ! diff -u ${./shell/theme/LUCIDE-LICENSE} ${generated}/LUCIDE-LICENSE; then
              echo "shell/theme/Icons.qml or LUCIDE-LICENSE is stale: run nix run .#update-icons" >&2
              exit 1
            fi
            touch $out
          '';
        # The settings check passes a good file through
        settings-good = checkSettings pkgs {
          outputs.main = "DP-1";
          palette.accent = "#ff8800";
          island = {
            closeDelay = 5000;
            hover.open = false;
            separator = "groove";
            scale = 1;
            # An old key, still read (with a warning at run time only)
            fullscreen.notifications = "show";
          };
          peek = {
            hold.level = 1500;
            hold.status = 2000;
            status = false;
            whileOpen = "after";
            click = "panel";
          };
          theme = {
            source = "palette";
            mode = "auto";
            labels = "caps";
          };
          bar = {
            right = [
              "layout"
              "tray"
              "battery"
            ];
            battery = "always";
            layout = "off";
            tray = {
              tint = "color";
              max = 0;
            };
          };
          workspaces.empty = false;
          tray.hide = [ ];
          fonts = {
            size = 13;
            ui = "JetBrains Mono";
            mono = "JetBrains Mono";
          };
          dock.sections = [
            {
              name = "find";
              items = [
                "launcher"
                "clipboard"
              ];
            }
            {
              name = "system";
              items = [ "power" ];
            }
          ];
          launcher = {
            frecency = 7;
            rows = 6;
            history = 0;
            shiftEnter = "run";
            escape = "close";
          };
          notifications.clickOpens = [
            {
              app = "niri";
              open = "clipboard";
            }
          ];
          clipboard = {
            max = 50;
            # An old key, still read (with a warning at run time only)
            maxItems = 200;
            pasteKeys = "shift-insert";
          };
        };
        # ... and fails a bad one, naming each problem
        settings-bad = pkgs.testers.testBuildFailure' {
          drv = checkSettings pkgs {
            bar = {
              left = "clock";
              battery = "sometimes";
              tray.tint = "grey";
              tray.max = 2.5;
            };
            colours.accent = "#ff8800";
            island.hover.openDelay = -1;
            island.opacity = 0.5;
            island.scale = 2;
            palette.accent = "not a colour";
            theme.source = "wallpaper";
            theme.mode = "dim";
            theme.labels = "small";
            peek.fullscreen = "loud";
            launcher.frecency = 0;
            launcher.rows = 0.5;
            launcher.history = 2.5;
            launcher.shiftEnter = "tab";
            launcher.escape = "back";
            clipboard.max = 0;
            clipboard.maxItems = -1;
            clipboard.pasteKeys = "insert";
          };
          expectedBuilderLogEntries = [
            "programs.myelin.settings has problems:"
            "unknown key colours"
            "bar.left should be array, not string"
            ''bar.battery should be one of "auto", "always", "off", not "sometimes"''
            ''bar.tray.tint should be one of "accent", "mono", "color", not "grey"''
            "bar.tray.max should be a whole number, not 2.5"
            "island.hover.openDelay should be at least 0, not -1"
            "island.opacity should be at least 0.8, not 0.5"
            "island.scale should be at most 1.5, not 2"
            "palette.accent is not a colour: not a colour"
            ''theme.source should be one of "gnome", "palette", not "wallpaper"''
            ''theme.mode should be one of "auto", "dark", "light", not "dim"''
            ''theme.labels should be one of "heading", "caps", not "small"''
            ''peek.fullscreen should be one of "quiet", "all", "none", not "loud"''
            "launcher.frecency should be at least 1, not 0"
            "launcher.rows should be at least 1, not 0.5"
            "launcher.history should be a whole number, not 2.5"
            ''launcher.shiftEnter should be one of "workspace", "run", not "tab"''
            ''launcher.escape should be one of "clear", "close", not "back"''
            "clipboard.max should be at least 1, not 0"
            "clipboard.maxItems should be at least 0, not -1"
            ''clipboard.pasteKeys should be one of "shift-insert", "auto", "ctrl-v", "ctrl-shift-v", not "insert"''
          ];
        };
      });

      # programs.myelin.enable: the package plus a systemd user service;
      # programs.myelin.settings: the system-wide settings file
      nixosModules.default = import ./nix/nixos-module.nix self;

      # programs.myelin.settings: the user's settings file (no service; the
      # NixOS module runs the shell). homeManagerModules is the older name.
      homeModules.default = import ./nix/hm-module.nix self;
      homeManagerModules.default = self.homeModules.default;

      formatter = forAllSystems (pkgs: pkgs.nixfmt);
    };
}
