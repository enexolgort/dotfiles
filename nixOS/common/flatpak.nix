# Flatpak apps from Flathub (flatpakApps), for desktop apps nixpkgs can't
# build reliably. Apps not in the list are left alone, so manual installs stay.
{
  pkgs,
  lib,
  vars,
  ...
}: let
  apps = vars.flatpakApps or [];
in
  lib.mkIf (vars.desktopEnable && apps != []) {
    services.flatpak.enable = true;

    # Type = simple so nixos-rebuild switch doesn't wait on the download.
    systemd.services.flatpak-apps = {
      wantedBy = ["multi-user.target"];
      wants = ["network-online.target"];
      after = ["network-online.target"];
      path = [pkgs.flatpak];
      serviceConfig.Type = "simple";
      script = ''
        flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
        flatpak install --noninteractive --or-update flathub ${lib.escapeShellArgs apps}
      '';
    };
  }
