# NixOS module: installs myelin and runs it as a systemd user service in the
# graphical session, with the lock screen's PAM service. programs.myelin.settings
# becomes the system-wide settings file /etc/xdg/myelin/settings.json, checked
# at build time (nix/settings-check.nix); each user's own file
# (~/.config/myelin/settings.json, by hand or home-manager's
# programs.myelin.settings, nix/hm-module.nix) wins over it.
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
    enable = lib.mkEnableOption "myelin, a Dynamic-Island-style desktop shell";

    package = lib.mkOption {
      type = lib.types.package;
      default = self.packages.${pkgs.stdenv.hostPlatform.system}.default;
      defaultText = lib.literalExpression "myelin.packages.\${system}.default";
      description = "The myelin package.";
    };

    settings = lib.mkOption {
      type = (pkgs.formats.json { }).type;
      default = { };
      example = lib.literalExpression ''
        {
          outputs.main = "DP-1";
          theme.mode = "dark";
          bar.right = [ "tray" "battery" ];
          idle.lock = 600;
        }
      '';
      description = ''
        System-wide settings for every user, the keys of myelin's
        settings.json (see its README), written to
        /etc/xdg/myelin/settings.json. A user's own
        ~/.config/myelin/settings.json (by hand, or home-manager's
        programs.myelin.settings) wins key by key. The build checks them
        with myelin's own settings check: an unknown key or a bad value fails
        it with the problems listed. A switch reloads them in the running
        shell.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    # With the session's tools from the dependency table
    # (packaging/deps.json, source "session"). Launched programs get the
    # user's PATH (not the package's), so tools they run are installed here.
    environment.systemPackages = [ cfg.package ] ++ (import ./deps.nix pkgs).session;

    # External monitors' brightness (ddcutil, DDC/CI) needs read/write access
    # to /dev/i2c-*: this loads i2c-dev and gives the seat's user access
    # (udev uaccess). Without it, no DDC sliders. Set it to false to opt out.
    hardware.i2c.enable = lib.mkDefault true;

    # The lock screen checks the password through PAM service "myelin"
    # (/etc/pam.d/myelin): pam_unix, plus fprintd first when the system turns
    # on fingerprint PAM, which the lock screen leaves out by default
    # (password only; it shows no fingerprint prompt).
    security.pam.services.myelin.fprintAuth = lib.mkDefault false;

    # A copy, not a store link: activation writes it next to the old one and
    # renames it over, which the shell's file watch sees like an editor's save
    environment.etc."xdg/myelin/settings.json" = lib.mkIf (cfg.settings != { }) {
      source = settingsFile;
      mode = "0444";
    };

    # The notification name is activated through myelin's unit, so a
    # notification sent before the session's target is up still lands here
    # (and no other daemon's activation file takes the name). Not with the
    # notifications module off in these settings (notifications.enable
    # false): the name is another daemon's then. An island.states that only
    # leaves notifications out (a file of the first version) turns the module
    # off too, but only in the running shell: this reads the key alone.
    services.dbus.packages = lib.mkIf (cfg.settings.notifications.enable or true) [
      (pkgs.writeTextDir "share/dbus-1/services/org.myelin.Notifications.service" ''
        [D-BUS Service]
        Name=org.freedesktop.Notifications
        Exec=${lib.getExe' pkgs.coreutils "false"}
        SystemdService=myelin.service
      '')
    ];

    systemd.user.services.myelin = {
      description = "myelin desktop shell";
      partOf = [ "graphical-session.target" ];
      after = [ "graphical-session.target" ];
      wantedBy = [ "graphical-session.target" ];
      # A notification can activate the unit before the compositor is up
      # (outside a graphical session too): skip instead of failing in a loop
      unitConfig.ConditionEnvironment = "WAYLAND_DISPLAY";
      # The shell calls the system's own tools (the dependency table's source
      # "system", packaging/deps.json): they must match the running
      # NetworkManager and systemd, so the unit keeps the system's PATH
      # instead of NixOS's minimal unit PATH.
      environment.PATH = lib.mkForce "/run/wrappers/bin:/etc/profiles/per-user/%u/bin:/run/current-system/sw/bin";
      # A switch that changes only the settings reloads the unit (the running
      # shell re-reads every settings file) instead of restarting it. A switch
      # that also changes the package restarts it anyway (a new ExecStart).
      reloadTriggers = lib.mkIf (cfg.settings != { }) [ settingsFile ];
      serviceConfig = {
        ExecStart = lib.getExe cfg.package;
        # "-": the /etc file's rename is already seen by the shell's watch;
        # a reload that can't reach the shell must not fail the switch
        ExecReload = "-${lib.getExe cfg.package} ipc --any-display call settings reload";
        Restart = "on-failure";
        RestartSec = 2;
      };
    };
  };
}
