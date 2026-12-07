# Prometheus node-exporter on :9100 (metricsEnable): CPU, memory, disks and
# temperatures for the bar's fleet constellation (quickshell/Fleet.qml).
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
}
