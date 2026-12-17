# home-manager module: programs.myelin.settings becomes the user's settings
# file ~/.config/myelin/settings.json, checked at build time
# (nix/settings-check.nix). It wins key by key over the system-wide file of
# the NixOS module (/etc/xdg/myelin/settings.json). This module neither
# installs nor runs myelin: the NixOS module does (programs.myelin.enable
# there); without it, this module only writes the file.
self:
{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.programs.myelin;
  settingsFile = import ./settings-check.nix {
    inherit pkgs;
    myelin = cfg.package;
    inherit (cfg) settings;
  };
in
{
  options.programs.myelin = {
    enable = lib.mkEnableOption "myelin's per-user settings file";

    package = lib.mkOption {
      type = lib.types.package;
      default = self.packages.${pkgs.stdenv.hostPlatform.system}.default;
      defaultText = lib.literalExpression "myelin.packages.\${system}.default";
      description = ''
        The myelin package whose settings check validates the file and whose
        `myelin ipc call settings reload` runs after a change: the one the
        NixOS module runs.
      '';
    };

    settings = lib.mkOption {
      type = (pkgs.formats.json { }).type;
      default = { };
      example = lib.literalExpression ''
        {
          island.output = "DP-1";
          clock.time = "h:mm AP";
          dock.sections = [
            { name = "find"; items = [ "launcher" "clipboard" ]; }
            { name = "rest"; items = [ "media" "sound" "power" ]; }
          ];
        }
      '';
      description = ''
        This user's settings, the keys of myelin's settings.json (see its
        README), written to ~/.config/myelin/settings.json; they win key by
        key over the NixOS module's programs.myelin.settings. The build checks
        them with myelin's own settings check: an unknown key or a bad value
        fails it with the problems listed. A hand-written file in its place
        makes home-manager stop: move it into this option first (or let
        home-manager back it up: home-manager.backupFileExtension, or
        `home-manager switch -b backup`).
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    xdg.configFile."myelin/settings.json" = lib.mkIf (cfg.settings != { }) {
      source = settingsFile;
      # The new file is a new store link, which the shell's file watch
      # doesn't see: tell the running shell to re-read it. The activation may
      # run outside the session (home-manager's NixOS unit: no display), and
      # quickshell only answers callers on its own display unless
      # --any-display; no running shell is fine.
      onChange = ''
        ${lib.getExe cfg.package} ipc --any-display call settings reload || true
      '';
    };
  };
}
