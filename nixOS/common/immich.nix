# Immich photo and video library on :2283 (immichEnable). Its storage lives on
# the media drive, so the mediaDir restic backup covers it, and so do Immich's
# own nightly database dumps (written to <library>/backups). Existing photos in
# mediaDir/Photo are added in the UI as an External Library, which Immich only
# reads; it never imports files placed in its own storage folder.
{
  lib,
  pkgs,
  vars,
  nixpkgs-unstable,
  ...
}: let
  library = "${vars.mediaDir}/immich";
  unstable = nixpkgs-unstable.legacyPackages.${pkgs.stdenv.hostPlatform.system};
in {
  # 26.05's Immich 2.x is end-of-life and marked insecure. Take Immich 3 and
  # its matching module from unstable until the 26.11 upgrade.
  disabledModules = ["services/web-apps/immich.nix"];
  imports = ["${nixpkgs-unstable}/nixos/modules/services/web-apps/immich.nix"];

  config = lib.mkIf vars.immichEnable {
    services.immich = {
      enable = true;
      package = unstable.immich;
      # Reached over the tailnet (tailscale0 is trusted); no openFirewall.
      host = "0.0.0.0";
      port = 2283;
      mediaLocation = library;
    };

    # The module only fixes permissions on an existing library folder.
    systemd.tmpfiles.rules = ["d ${library} 0700 immich immich -"];

    # The media drive is mounted with nofail: don't fill the root disk if it's missing.
    systemd.services.immich-server.unitConfig.RequiresMountsFor = [library];

    # Read files that SFTP uploads into Photo with group-only permissions.
    users.users.immich.extraGroups = ["media"];
  };
}
