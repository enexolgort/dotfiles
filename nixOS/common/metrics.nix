# The bar's constellation (quickshell/Fleet.qml) on servers (metricsEnable):
# node-exporter on :9100 for CPU, memory, disks and temperatures, and the
# service list it shows over SSH (scripts/fleet-units.sh), where the main
# user may start or restart a service and read its logs without sudo.
# The firewall stays shut: only tailscale0, a trusted interface, reaches it.
{
  lib,
  vars,
  ...
}:
lib.mkIf vars.metricsEnable {
  services.prometheus.exporters.node = {
    enable = true;
    port = 9100;
    enabledCollectors = ["hwmon"];
  };

  # Start and restart only: no stop, no enable, no other root action.
  security.polkit.enable = true;
  security.polkit.extraConfig = ''
    polkit.addRule(function(action, subject) {
      if (action.id == "org.freedesktop.systemd1.manage-units" && subject.user == "${vars.username}") {
        var verb = action.lookup("verb");
        if (verb == "start" || verb == "restart") {
          return polkit.Result.YES;
        }
      }
    });
  '';
  users.users.${vars.username}.extraGroups = ["systemd-journal"];
}
