# NixOS module: installs myelin and runs it as a systemd user service in the
# graphical session, with the lock screen's PAM service. Settings stay a file
# (~/.config/myelin/settings.json), written by hand or by the user's
# dotfiles; typed settings options come later.
self:
{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.programs.myelin;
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
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [
      cfg.package
      # notify-send: myelin is the notification daemon, so scripts and the
      # user expect the matching sender (the shell itself never calls it)
      pkgs.libnotify
      # The launcher's default launcher.terminal: starts apps that need a
      # terminal (Terminal=true) in the user's preferred one
      pkgs.xdg-terminal-exec
      # xdg-open: opens links from notifications. Launched programs get the
      # user's PATH (not the package's), so tools they run are installed here
      pkgs.xdg-utils
    ];

    # External monitors' brightness (ddcutil, DDC/CI) needs read/write access
    # to /dev/i2c-*: this loads i2c-dev and gives the seat's user access
    # (udev uaccess). Without it, no DDC sliders. Set it to false to opt out.
    hardware.i2c.enable = lib.mkDefault true;

    # The lock screen checks the password through PAM service "myelin"
    # (/etc/pam.d/myelin): pam_unix, plus fprintd first when the system turns
    # on fingerprint PAM, which the lock screen leaves out by default
    # (password only; it shows no fingerprint prompt).
    security.pam.services.myelin.fprintAuth = lib.mkDefault false;

    # The notification name is activated through myelin's unit, so a
    # notification sent before the session's target is up still lands here
    # (and no other daemon's activation file takes the name)
    services.dbus.packages = [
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
      # The shell calls the system's own nmcli, loginctl, systemctl and busctl:
      # they must match the running NetworkManager and systemd, so the unit
      # keeps the system's PATH instead of NixOS's minimal unit PATH.
      environment.PATH = lib.mkForce "/run/wrappers/bin:/etc/profiles/per-user/%u/bin:/run/current-system/sw/bin";
      serviceConfig = {
        ExecStart = lib.getExe cfg.package;
        Restart = "on-failure";
        RestartSec = 2;
      };
    };
  };
}
