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
      checkSettings = pkgs: checkSettingsOf pkgs (myelinOf pkgs);
      # ... by the settings check of another build of the package
      checkSettingsOf =
        pkgs: myelin: settings:
        import ./nix/settings-check.nix { inherit pkgs myelin settings; };
      # The package
      myelinOf = pkgs: self.packages.${pkgs.stdenv.hostPlatform.system}.default;
      # A build of the package (base) with more module folders laid into
      # shell/modules/ (a folder of nix/tests/) before the build, its module
      # list generated with them
      withModules =
        base: modules:
        base.overrideAttrs (old: {
          pname = "myelin-test-modules";
          postPatch = (old.postPatch or "") + ''
            mkdir -p shell/modules
            cp -r ${modules}/. shell/modules/
            chmod -R u+w shell/modules
          '';
        });
      # The package without its module folders, the core alone (whatever
      # modules shell/modules/ holds, also none): the base of the checks
      # that must not depend on them
      coreOnly =
        pkgs:
        (myelinOf pkgs).overrideAttrs (old: {
          pname = "myelin-test-modules";
          postPatch = (old.postPatch or "") + ''
            rm -rf shell/modules
          '';
        });
      # A boot of a build of the package offscreen, its IPC answers and its
      # log checked (nix/boot-check.nix)
      bootCheck =
        pkgs: name: myelin: expect:
        import ./nix/boot-check.nix ({ inherit pkgs name myelin; } // expect);
      # What the core alone has, read from shell/ (nix/core.nix): `island
      # views` of a boot without modules (tabs as "|"), the view ids, the
      # states island.states turns on, the IPC targets
      core = import ./nix/core.nix {
        inherit (nixpkgs) lib;
        shell = ./shell;
      };
      # The core alone with a stand-in for a state of island.states' first
      # version that is a module now (nix/tests/modules-states: `network`)
      # and the probe of modules-probe (never a state, on by default)
      statesShell =
        pkgs:
        withModules (withModules (coreOnly pkgs) ./nix/tests/modules-probe) ./nix/tests/modules-states;
      # The probe's panel (nix/tests/modules-probe) as `island views` lists it
      probeView = {
        id = "probe";
        title = "Probe";
        group = "connect";
        order = 25;
        on = "on";
      };
      # What statesShell answers to `island views`, network on or off
      statesViews =
        network:
        core.viewsWith [
          {
            id = "network";
            title = "Network";
            group = "connect";
            order = 10;
            on = network;
          }
          probeView
        ];
      # A settings file that sets island.states as one of the first version
      # does: the core's states, not network (a state then, a module now)
      statesV1Settings = {
        island.states = core.states;
      };
      # The native QML modules (plugin/: pairing agent, logind), and the import
      # dir they land in
      plugin = pkgs: pkgs.callPackage ./nix/plugin.nix { };
      pluginQml = pkgs: "${plugin pkgs}/lib/qt-6/qml";
      # The dependency table (packaging/deps.json) as packages
      deps = pkgs: import ./nix/deps.nix pkgs;
      # nix/modules/gen.py --valid over a shell folder: the module rules
      checkModules =
        pkgs: name: shell:
        pkgs.runCommand name { nativeBuildInputs = [ pkgs.python3 ]; } ''
          python3 ${./nix/modules}/gen.py --valid --deps ${./packaging/deps.json} ${shell}
          touch $out
        '';
      # The .SRCINFO of the PKGBUILD in the current folder, on stdout
      printSrcinfo =
        pkgs: "MAKEPKG_CONF=${pkgs.pacman}/etc/makepkg.conf ${pkgs.pacman}/bin/makepkg --printsrcinfo";
      # A command run in the repo (it writes files there)
      inRepo =
        pkgs: name: text:
        pkgs.writeShellApplication {
          inherit name;
          runtimeInputs = [ pkgs.python3 ];
          text = ''
            if [ ! -e flake.nix ] || [ ! -e shell/shell.qml ]; then
              echo "Run this in the myelin repo (it writes files there)." >&2
              exit 1
            fi
            ${text}
          '';
        };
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
        # `nix run .#update-modules` in the repo: rewrites shell/generated/Modules.qml,
        # the list of shell/modules/*, Panels.qml, their panels' views,
        # PartViews.qml, their bar parts, and Mains.qml, their Main.qml
        # (nix/modules/gen.py, after its checks)
        update-modules = inRepo pkgs "myelin-update-modules" "python3 nix/modules/gen.py shell";
        # `nix run .#update-deps` in the repo: rewrites what derives from
        # packaging/deps.json (shell/generated/Deps.qml, README's Dependencies)
        update-deps = inRepo pkgs "myelin-update-deps" "python3 packaging/deps.py";
        # `nix run .#update-packaging` in the repo (as a user, not root):
        # rewrites the AUR and Debian packages' generated parts from
        # packaging/deps.json and VERSION (packaging/distro.py; its arguments,
        # e.g. --sha256 at a release, pass through), then each PKGBUILD's
        # .SRCINFO (makepkg --printsrcinfo)
        update-packaging = inRepo pkgs "myelin-update-packaging" ''
          python3 packaging/distro.py "$@"
          for dir in packaging/aur/*/; do
            (cd "$dir" && ${printSrcinfo pkgs} > .SRCINFO.new)
            mv "$dir.SRCINFO.new" "$dir.SRCINFO"
            echo "Wrote $dir.SRCINFO."
          done
        '';
        # `nix run .#update-settings-docs` in the repo: rewrites README's settings
        # key reference from the keys (nix/settings-check/docs.py, run by this
        # flake's quickshell)
        update-settings-docs =
          inRepo pkgs "myelin-update-settings-docs"
            "python3 nix/settings-check/docs.py --quickshell ${
              pkgs.lib.getExe self.packages.${pkgs.stdenv.hostPlatform.system}.default
            }";
      });

      devShells = forAllSystems (pkgs: {
        default = pkgs.mkShell {
          # The shell's tools from the dependency table (packaging/deps.json),
          # as the package's launcher has them
          packages = [
            pkgs.quickshell
            pkgs.kdePackages.qtdeclarative # qmllint, qmlls, qmlformat
            pkgs.nixfmt
            pkgs.python3 # nix/modules/gen.py, packaging/deps.py
          ]
          ++ (deps pkgs).path;
          # nix/qmllint.sh shell $QML_DIRS
          QML_DIRS = "${pkgs.quickshell}/lib/qt-6/qml ${pkgs.kdePackages.qtdeclarative}/lib/qt-6/qml ${pluginQml pkgs}";
          # `quickshell -p shell` finds Myelin.Bluez and Myelin.Logind (the
          # package's launcher sets the same)
          QML_IMPORT_PATH = pluginQml pkgs;
          # The wallpaper's image formats (webp, tiff, avif, jxl, heif), as in
          # the package's launcher; quickshell's own wrapper prefixes its dirs
          QT_PLUGIN_PATH =
            pkgs.lib.concatMapStringsSep ":" (p: "${p}/lib/qt-6/plugins")
              (deps pkgs).qtPlugins;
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
        # The committed shell/generated/Modules.qml, Panels.qml, PartViews.qml
        # and Mains.qml are what nix/modules/gen.py writes for shell/modules/*
        # (a module, panel, bar part or Main.qml added or removed without
        # `nix run .#update-modules`)
        modules-current =
          pkgs.runCommand "myelin-modules-current" { nativeBuildInputs = [ pkgs.python3 ]; }
            ''
              python3 ${./nix/modules}/gen.py --current ${./shell}
              touch $out
            '';
        # The modules follow their rules (nix/modules/gen.py: folder names,
        # light manifests, imports between modules and layers, deps, panels,
        # bar parts, peek contents, Main.qml, IPC targets)
        modules-valid = checkModules pkgs "myelin-modules-valid" ./shell;
        # ... and a tree that breaks each rule fails, naming every problem:
        # shell/ with nix/tests/modules-bad/ laid over it
        modules-bad = pkgs.testers.testBuildFailure' {
          drv = checkModules pkgs "myelin-modules-bad" (
            pkgs.runCommand "myelin-modules-bad-tree" { } ''
              cp -r ${./shell} $out
              chmod -R u+w $out
              cp -r ${./nix/tests/modules-bad}/. $out/
            ''
          );
          expectedBuilderLogEntries = [
            "modules: modules/Bad-Name: a module's folder name is [a-z][a-z0-9_]* (it is its id)"
            "modules: modules/nomanifest: no Module.qml (every module folder has its manifest)"
            "modules: modules/README.md: only module folders belong in modules/"
            "modules: modules/probe/Module.qml: imports qs.services; a manifest imports only QtQuick, Quickshell, qs.registry"
            ''modules: modules/probe/Module.qml: name "other" is not its folder's name "probe"''
            ''modules: modules/probe/Module.qml: needs "ghost", which is no module''
            ''modules: modules/probe/Module.qml: deps names "nosuchtool", which is not in the dependency table''
            ''modules: modules/probe2/Module.qml: imports "."; a manifest imports only QtQuick, Quickshell, qs.registry''
            "modules: modules/probe2/Module.qml: the root object is QtObject, not ModuleSpec"
            ''modules: modules/probe2/Module.qml: no name: "probe2" (a string literal, the folder's name)''
            "modules: modules: singleton ProbeService is in more than one module: probe, probe2"
            "modules: modules/probe2/Probe2View.qml: imports qs.modules.probe, which modules/probe2/Module.qml doesn't list in needs"
            "modules: island/Leak.qml: imports qs.modules.probe; only generated/ imports modules (the layers below never do)"
            "modules: lock/LeakQuoted.qml: imports qs.modules.probe; only generated/ imports modules (the layers below never do)"
            "modules: lib/Leak.qml: imports Qt.labs.folderlistmodel; lib/ imports only QtQuick, QtQml, Quickshell and their submodules"
            "modules: lib/Leak.qml: imports QtQuickExtras; lib/ imports only QtQuick, QtQml, Quickshell and their submodules"
            "modules: lib/Leak.qml: imports qs.services; lib/ imports only QtQuick, QtQml, Quickshell and their submodules"
            ''modules: lib/Leak.qml: imports "../theme"; lib/ imports only QtQuick, QtQml, Quickshell and their submodules''
            ''modules: modules/probe/Module.qml: panel probe has no view: Qt.resolvedUrl("<Name>.qml")''
            "modules: modules/probe/Module.qml: panel tray: tray is a core view's id or a mode (registry/Views.qml)"
            "modules: modules/probe/Module.qml: panel tray: its view TraysView.qml doesn't exist"
            ''modules: modules/probe/Module.qml: panel shared: its view is no Qt.resolvedUrl("<Name>.qml") of a string literal''
            ''modules: modules/probe/Module.qml: panel pathy: its view "../x.qml" is no <Name>.qml beside the manifest (a type name)''
            ''modules: modules/probe/Module.qml: a panel has no name: "<id>" (a string literal)''
            ''modules: modules/probe/Module.qml: a bar part has no name: "<name>" (a string literal)''
            "modules: modules/probe/Module.qml: bar part clock: clock is a core part's name (registry/BarParts.qml)"
            "modules: modules/probe/Module.qml: bar part clock: its part ClockPart.qml doesn't exist"
            ''modules: modules/probe/Module.qml: bar part pathy: its part "../island/bar/BarPart.qml" is no <Name>.qml beside the manifest (a type name)''
            ''modules: modules/probe/Module.qml: bar part shared has no part: Qt.resolvedUrl("<Name>.qml")''
            "modules: modules: bar part shared is in more than one module: probe, probe3"
            "modules: modules/probe3/Module.qml: bar part twice is declared more than once"
            "modules: modules/probe/Module.qml: peek ghost: its content GhostPeek.qml doesn't exist"
            ''modules: modules/probe/Module.qml: peek (no kind): its content is no Qt.resolvedUrl("<Name>.qml") of a string literal''
            ''modules: modules/probe/Module.qml: peek pathy: its content "../island/PeekContent.qml" is no <Name>.qml beside the manifest (a type name)''
            "modules: modules: panel shared is in more than one module: probe, probe3"
            "modules: modules/probe3/Module.qml: panel bar: bar is a core view's id or a mode (registry/Views.qml)"
            "modules: modules/probe3/Module.qml: panel twice is declared more than once"
            ''modules: modules/probe/Main.qml: an IpcHandler has no target: "<name>" (a string literal)''
            "modules: modules/probe/ProbeService.qml: has an IpcHandler; in a module only Main.qml may (its services can live while the module is off)"
            "modules: modules/probe3/ThreeView.qml: has an IpcHandler; in a module only Main.qml may (its services can live while the module is off)"
            "modules: modules/probe2/Main.qml: is a singleton (pragma Singleton); Main.qml is a Scope the shell creates while the module is on"
            "modules: modules/probe3/Main.qml: the root object is Item, not Scope"
            "modules: modules: IPC target island is declared more than once: modules/probe3/Main.qml, modules/probe4/Main.qml, shell.qml"
            "modules: modules: IPC target settings is declared more than once: modules/probe/Main.qml, services/Settings.qml"
            "modules: modules: IPC target twin is declared more than once: modules/probe/Main.qml, modules/probe3/Main.qml"
            "modules: modules: IPC target idle is declared more than once: modules/probe4/Main.qml, shell.qml"
            "modules: modules: IPC target lock is declared more than once: modules/probe4/Main.qml, shell.qml"
            "modules: modules: IPC target tray is declared more than once: modules/probe4/Main.qml, shell.qml"
          ];
        };
        # The other spellings a manifest and a Main.qml may use (the registry
        # or Quickshell under a qualifier, single quotes, panels and bar parts
        # in a list or alone) pass, their panels' views reach
        # generated/Panels.qml, their bar parts generated/PartViews.qml and
        # their Main.qml generated/Mains.qml, each gated by its module's enable
        # key; a Main.qml added without regenerating and a stale Panels.qml or
        # PartViews.qml fail --current, the allowlist (nix/modules/coupled.txt's form) lets a
        # listed import through and refuses an entry no file needs, and a
        # module's gallery fixture that breaks the rules is left out: shell/
        # with nix/tests/modules-allow/tree/ laid over it
        modules-allow =
          let
            dir = ./nix/tests/modules-allow;
          in
          pkgs.runCommand "myelin-modules-allow" { nativeBuildInputs = [ pkgs.python3 ]; } ''
            cp -r ${./shell} tree
            chmod -R u+w tree
            cp -r ${dir}/tree/. tree/
            chmod -R u+w tree
            cp ${dir}/allowed.txt ${dir}/stale.txt .
            gen() { python3 ${./nix/modules}/gen.py --deps ${./packaging/deps.json} "$@"; }
            gen --allow allowed.txt tree
            grep -q 'M_alpha.Module {}' tree/generated/Modules.qml
            grep -q 'M_probe.Module {}' tree/generated/Modules.qml
            grep -q 'M_probe.OtherView {' tree/generated/Panels.qml
            grep -q 'viewId: "other"' tree/generated/Panels.qml
            grep -q 'viewId: "alpha_two"' tree/generated/Panels.qml
            grep -B4 'viewId: "other"' tree/generated/Panels.qml | grep -q 'model: Settings.moduleOn("probe") ? 1 : 0'
            grep -B4 'viewId: "alpha_two"' tree/generated/Panels.qml | grep -q 'model: Settings.moduleOn("alpha") ? 1 : 0'
            grep -q '"alpha_dot": Settings.moduleOn("alpha") ? c0 : null,' tree/generated/PartViews.qml
            grep -q '"meter": Settings.moduleOn("probe") ? c1 : null' tree/generated/PartViews.qml
            grep -A1 'property Component c0: Component {' tree/generated/PartViews.qml | grep -q 'M_alpha.AlphaPart {}'
            grep -A1 'property Component c1: Component {' tree/generated/PartViews.qml | grep -q 'M_probe.MeterPart {}'
            grep -q 'active: Settings.moduleOn("alpha")' tree/generated/Mains.qml
            grep -q 'M_alpha.Main {}' tree/generated/Mains.qml
            if grep -q 'M_probe.Main' tree/generated/Mains.qml; then
              echo "a module without Main.qml reached Mains.qml" >&2
              exit 1
            fi
            gen --current tree
            sed "s/'alpha'/'probe'/" tree/modules/alpha/Main.qml > tree/modules/probe/Main.qml
            if gen --current tree 2> current.log; then
              echo "a Main.qml added without regenerating passed --current" >&2
              exit 1
            fi
            echo "modules: shell/generated/Mains.qml is stale: run nix run .#update-modules" > want.log
            diff -u want.log current.log
            gen --allow allowed.txt tree
            grep -q 'M_probe.Main {}' tree/generated/Mains.qml
            gen --current tree
            echo "// edited" >> tree/generated/Panels.qml
            if gen --current tree 2> current.log; then
              echo "a stale Panels.qml passed --current" >&2
              exit 1
            fi
            echo "modules: shell/generated/Panels.qml is stale: run nix run .#update-modules" > want.log
            diff -u want.log current.log
            gen --allow allowed.txt tree
            echo "// edited" >> tree/generated/PartViews.qml
            if gen --current tree 2> current.log; then
              echo "a stale PartViews.qml passed --current" >&2
              exit 1
            fi
            echo "modules: shell/generated/PartViews.qml is stale: run nix run .#update-modules" > want.log
            diff -u want.log current.log
            if gen --valid --allow stale.txt tree 2> stale.log; then
              echo "an allowlist entry no file needs passed" >&2
              exit 1
            fi
            echo "modules: stale.txt:4: shell.qml no longer imports qs.modules.probe: remove the entry" > want.log
            diff -u want.log stale.log
            touch $out
          '';
        # The shell without its modules (the core alone) boots clean: its views
        # are the core's (`island views`), its IPC targets too
        modules-none = bootCheck pkgs "myelin-modules-none" (coreOnly pkgs) {
          calls = [
            {
              call = [
                "island"
                "views"
              ];
              answer = core.views;
            }
          ];
          targets = core.targets;
        };
        # ... and with a module added to the core alone (nix/tests/modules-probe:
        # a panel, a bar part, a key, Main.qml with an IPC target): its panel
        # joins the views in its group's order, on with its module, its bar
        # part the default of its zone's key by its order, and its target
        # answers with its key's default
        modules-probe =
          bootCheck pkgs "myelin-modules-probe" (withModules (coreOnly pkgs) ./nix/tests/modules-probe)
            {
              calls = [
                {
                  call = [
                    "island"
                    "views"
                  ];
                  answer = core.viewsWith [ probeView ];
                }
                {
                  call = [
                    "probe"
                    "ping"
                  ];
                  answer = "pong";
                }
                {
                  call = [
                    "probe"
                    "right"
                  ];
                  answer = "layout,tray,battery,probe";
                }
              ];
              targets = core.targets ++ [ "probe" ];
            };
        # statesShell with a settings file of the first version: its
        # island.states leaves out network (a state then, a module now), so
        # network is off (its view, its IPC target), while a module that was
        # never a state (probe) stays on; no warning
        modules-states = bootCheck pkgs "myelin-modules-states" (statesShell pkgs) {
          settings = statesV1Settings;
          calls = [
            {
              call = [
                "island"
                "views"
              ];
              answer = statesViews "off";
            }
          ];
          targets = core.targets ++ [ "probe" ];
        };
        # ... and with network.enable set too (to its default), that key wins:
        # network is on
        modules-states-enable = bootCheck pkgs "myelin-modules-states-enable" (statesShell pkgs) {
          settings = statesV1Settings // {
            network.enable = true;
          };
          calls = [
            {
              call = [
                "island"
                "views"
              ];
              answer = statesViews "on";
            }
          ];
          targets = core.targets ++ [
            "network"
            "probe"
          ];
        };
        # ... and one whose island.states names network: it stays on, and
        # the name is no unknown one (no warning)
        modules-states-listed = bootCheck pkgs "myelin-modules-states-listed" (statesShell pkgs) {
          settings = statesV1Settings // {
            island.states = statesV1Settings.island.states ++ [ "network" ];
          };
          calls = [
            {
              call = [
                "island"
                "views"
              ];
              answer = statesViews "on";
            }
          ];
          targets = core.targets ++ [
            "network"
            "probe"
          ];
        };
        # The committed shell/generated/Deps.qml and README's Dependencies
        # section are what packaging/deps.py writes from packaging/deps.json
        deps-current = pkgs.runCommand "myelin-deps-current" { nativeBuildInputs = [ pkgs.python3 ]; } ''
          python3 ${./packaging/deps.py} --check --deps ${./packaging/deps.json} \
            --qml ${./shell/generated/Deps.qml} --readme ${./README.md}
          touch $out
        '';
        # The AUR and Debian packages' generated parts are what
        # packaging/distro.py writes from packaging/deps.json and VERSION
        # (and the shell's QML imports are the table's qml-module entries);
        # every entry's packages.nix is a package of this nixpkgs; the fonts
        # the other packages bundle are the release nixpkgs' adwaita-fonts is
        packaging-current =
          let
            table = (builtins.fromJSON (builtins.readFile ./packaging/deps.json)).deps;
            noAttr = builtins.filter (
              d: !pkgs.lib.hasAttrByPath (pkgs.lib.splitString "." d.packages.nix) pkgs
            ) table;
            bundle = (builtins.head (builtins.filter (d: d.bundled or false) table)).bundle;
            nixFonts = builtins.head (deps pkgs).fonts;
            bundleHash = builtins.convertHash {
              hash = bundle.sha256;
              hashAlgo = "sha256";
              toHashFormat = "sri";
            };
            src = pkgs.lib.fileset.toSource {
              root = ./.;
              fileset = pkgs.lib.fileset.unions [
                ./VERSION
                ./packaging
                ./shell
              ];
            };
          in
          pkgs.runCommand "myelin-packaging-current" { nativeBuildInputs = [ pkgs.python3 ]; } ''
            ${pkgs.lib.concatMapStrings (d: ''
              echo "packaging/deps.json: ${d.id}: packages.nix ${d.packages.nix} is no package of nixpkgs" >&2
            '') noAttr}
            ${pkgs.lib.optionalString
              (nixFonts.version != bundle.version || nixFonts.src.outputHash != bundleHash)
              ''
                echo "packaging/deps.json: the fonts' bundle (${bundle.version}) is not nixpkgs' ${nixFonts.name} (${nixFonts.src.outputHash}): update bundle.version and bundle.sha256" >&2
                exit 1
              ''
            }
            ${pkgs.lib.optionalString (noAttr != [ ]) "exit 1"}
            python3 ${src}/packaging/distro.py --check --root ${src}
            touch $out
          '';
        # The committed .SRCINFO files are what makepkg --printsrcinfo makes
        # of their PKGBUILDs
        aur-srcinfo-current =
          pkgs.runCommand "myelin-aur-srcinfo-current" { nativeBuildInputs = [ pkgs.pacman ]; }
            ''
              stale=0
              for dir in ${./packaging/aur}/*/; do
                name=$(basename "$dir")
                mkdir "$name"
                cp "$dir/PKGBUILD" "$name/"
                (cd "$name" && ${printSrcinfo pkgs} > .SRCINFO)
                if ! diff -u "$dir/.SRCINFO" "$name/.SRCINFO"; then
                  echo "packaging/aur/$name/.SRCINFO is stale: run nix run .#update-packaging" >&2
                  stale=1
                fi
              done
              [ "$stale" = 0 ]
              touch $out
            '';
        # The PKGBUILDs as bash (the variables makepkg reads or sets are
        # neither unused nor unset)
        aur-shellcheck =
          pkgs.runCommand "myelin-aur-shellcheck" { nativeBuildInputs = [ pkgs.shellcheck ]; }
            ''
              shellcheck -s bash -e SC2034,SC2154 ${./packaging/aur}/*/PKGBUILD
              touch $out
            '';
        # The Debian files parse (dpkg-parsechangelog, python-debian's control
        # and copyright parsers), dpkg-source builds a source package of them
        # with the fields packaging/obs/myelin.dsc has, and debian/rules finds
        # the fonts tarball where the build service puts it
        debian-lint =
          pkgs.runCommand "myelin-debian-lint"
            {
              nativeBuildInputs = [
                pkgs.dpkg
                pkgs.gnumake
                (pkgs.python3.withPackages (p: [ p.python-debian ]))
              ];
            }
            ''
              python3 ${./nix/debian-lint.py} ${./packaging/obs}
              touch $out
            '';
        # README's settings key reference (every key's description and default)
        # is what nix/settings-check/docs.py writes from the keys
        settings-docs-current =
          pkgs.runCommand "myelin-settings-docs-current" { nativeBuildInputs = [ pkgs.python3 ]; }
            ''
              python3 ${./nix/settings-check}/docs.py --check \
                --quickshell ${pkgs.lib.getExe self.packages.${pkgs.stdenv.hostPlatform.system}.default} \
                --shell ${./shell} --readme ${./README.md}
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
            # Old keys, still read (with a warning at run time only)
            fullscreen.notifications = "show";
            peek = {
              volume = 800;
              brightness = 0;
              keyboard = 2000;
            };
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
            pasteKeys = "shift-insert";
          };
          # Keys renamed to the design's names, and the design's new display.min
          display = {
            step = 10;
            ddc = false;
            min = 5;
          };
          wallpaper.folder = "~/Walls";
          notifications.history.max = 50;
        };
        # The old keys' other values pass too: "wait", a fraction, a value
        # at its default (not set), the old names of renamed keys
        settings-good-old = checkSettings pkgs {
          island = {
            fullscreen.notifications = "wait";
            peek = {
              volume = -1;
              brightness = 2.5;
            };
          };
          brightness = {
            step = 10;
            ddc = false;
            # raw units, not display.min's percent: stands for it, nothing written
            min = 0;
          };
          wallpaper.dir = "/srv/walls";
          notifications.history.maxCount = 50;
        };
        # A file naming views and bar parts this myelin doesn't have (a module
        # removed since) passes: the names are only printed, the shell leaves
        # them out and keeps the rest of each list
        settings-ids = checkSettings pkgs {
          island.states = [
            "launcher"
            "ghost"
          ];
          bar.right = [
            "layout"
            "gone"
            "battery"
            "gone"
          ];
          dock = {
            items = [
              "ghost"
              "power"
            ];
            sections = [
              {
                name = "find";
                items = [
                  "launcher"
                  "ghost"
                ];
              }
              {
                name = "gone";
                items = [ "nothing" ];
              }
            ];
          };
        };
        # A module's keys join the check (nix/tests/settings-modules: the
        # derived probe.enable, its rules, an old key, a key of its bar part);
        # its other files (a singleton Qt can't build) stay out of the check
        settings-modules = checkSettingsOf pkgs (withModules (myelinOf pkgs) ./nix/tests/settings-modules) {
          probe = {
            enable = false;
            interval = 10;
            mode = "slow";
            views = [
              "tray"
              "ghost"
            ];
            # An old key, still read (with a warning at run time only)
            minutes = 2;
          };
          bar.probe.dots = 5;
        };
        # ... and modules whose keys break the rules fail it, naming each
        # (nix/tests/settings-modules-bad), as do the file's problems with them
        settings-modules-bad = pkgs.testers.testBuildFailure' {
          drv = checkSettingsOf pkgs (withModules (myelinOf pkgs) ./nix/tests/settings-modules-bad) {
            probe = {
              enable = false;
              count = 2;
            };
          };
          expectedBuilderLogEntries = [
            "the package's settings keys (core or a module's) break the key rules:"
            "module probe: outputs belongs to the core settings; its keys under it are left out"
            ''module probe: prefix "two words" is not one word''
            "module probe: bar.caption belongs to the core settings; its keys under it are left out"
            "module probe: probe.enable should be a boolean"
            "module probe: key other.thing is outside its prefixes (probe, outputs, two words) and bar.<its bar part>"
            "module probe: key probe.count: its default should be at least 1, not 0"
            "module probe: key probe.size is declared twice (or holds other keys)"
            "module probe: key probe.size.inner is inside key probe.size"
            ''module probe: key probe.list: among "colours" is no set (views, states, barParts)''
            ''module probe: key probe.views: its default names "ghost", not in its set''
            "module probe: key probe.table: a default is a value or a list, not an object"
            "module probe: key probe.nothing has no default (value)"
            ''module probe: key "probe" is no key path (words joined by dots)''
            "module probe: key probe.old is replaced by probe.gone, which is no key (or an old one)"
            "module probe_two: probe is module probe's too; its keys under it are left out"
            "module probe_two: its prefixes leave out its name, so it has no probe_two.enable"
            "programs.myelin.settings has problems:"
            "unknown key probe.count"
          ];
        };
        # A module removed since (the probe of modules-probe, against the core
        # alone): a file naming its panel in an id list only gets a warning
        # (the list keeps its other names), but its own keys are unknown keys,
        # a problem like a typo (remove them too)
        settings-removed-module = pkgs.testers.testBuildFailure' {
          drv = checkSettingsOf pkgs (coreOnly pkgs) {
            probe.enable = true;
            dock.sections = [
              {
                name = "connect";
                items = [
                  "tray"
                  "probe"
                ];
              }
            ];
          };
          expectedBuilderLogEntries = [
            "programs.myelin.settings names what this myelin doesn't have (left out):"
            ''unknown name "probe" in dock.sections, left out (known: ${builtins.concatStringsSep ", " core.ids})''
            "programs.myelin.settings has problems:"
            "unknown key probe"
          ];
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
            island.peek.volume = -2;
            island.peek.brightness = "fast";
            island.peek.keyboard = true;
            island.fullscreen.notifications = "loud";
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
            clipboard.pasteKeys = "insert";
            brightness.step = 60;
            display.step = 0;
            wallpaper.dir = "Pictures";
            notifications.history.maxCount = 2.5;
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
            "island.peek.volume should be at least -1, not -2"
            "island.peek.brightness should be number, not string"
            "island.peek.keyboard should be number, not boolean"
            ''island.fullscreen.notifications should be one of "", "wait", "show", not "loud"''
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
            ''clipboard.pasteKeys should be one of "shift-insert", "auto", "ctrl-v", "ctrl-shift-v", not "insert"''
            "brightness.step should be at most 50, not 60"
            "display.step should be at least 1, not 0"
            ''wallpaper.dir should look like an absolute path or ~/…, not "Pictures"''
            "notifications.history.maxCount should be a whole number, not 2.5"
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
