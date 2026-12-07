{
  config,
  pkgs,
  lib,
  vars,
  ...
}: {
  services.jellyfin = {
    enable = vars.jellyfinEnable;
    openFirewall = false;
    dataDir = vars.jellyfinDataDir;
    # Inside dataDir so it follows it off the root disk; backups exclude it.
    cacheDir = "${vars.jellyfinDataDir}/cache";
  };

  # Jellyfin's database keeps absolute paths (images, library folders), so data
  # moved out of /var/lib/jellyfin is still looked up there. Plain `L` never
  # replaces a real directory that's already there.
  systemd.tmpfiles.rules = lib.optional (vars.jellyfinEnable && vars.jellyfinDataDir != "/var/lib/jellyfin") "L /var/lib/jellyfin - - - - ${vars.jellyfinDataDir}";

  systemd.services.jellyfin = {
    after = ["network-online.target"];
    wants = ["network-online.target"];
  };
}
