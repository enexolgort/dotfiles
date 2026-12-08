# The login screen as Quickshell (quickshellGreeterEnable), in place of SDDM:
# greetd runs greeter/shell.qml in cage, which matches the lock screen and
# starts Hyprland through uwsm like SDDM did. The session copies its wallpaper
# and colours to /var/lib/qs-greeter (hypr/scripts/greeter-sync.sh), since the
# greeter user can't read the home folder. If it ever fails to start, log in
# on a text console (Ctrl+Alt+F2) and roll back.
{
  config,
  pkgs,
  lib,
  vars,
  ...
}:
lib.mkIf (vars.desktopEnable && vars.quickshellGreeterEnable) {
  services.displayManager.sddm.enable = lib.mkForce false;

  services.greetd = {
    enable = true;
    settings.default_session = {
      user = "greeter";
      command = lib.concatStringsSep " " [
        "env"
        "GREETER_USER=${vars.username}"
        "GREETER_SESSION='${config.programs.uwsm.package}/bin/uwsm start -e -D Hyprland hyprland.desktop'"
        "XKB_DEFAULT_LAYOUT=${vars.keyMap}"
        # The greeter has no home to keep Quickshell's cache in.
        "XDG_CACHE_HOME=/tmp/qs-greeter"
        "XDG_STATE_HOME=/tmp/qs-greeter"
        "${pkgs.cage}/bin/cage -s -m last --"
        "${pkgs.quickshell}/bin/quickshell -p ${../greeter}"
      ];
    };
  };

  systemd.tmpfiles.rules = ["d /var/lib/qs-greeter 0755 ${vars.username} users -"];
}
