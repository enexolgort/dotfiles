# Builds the hermes-man-page sandbox image (hermesAgentEnable) from the
# man-page repo install.sh clones into projectsDir. Only when the image is
# missing or Dockerfile/lookup.sh changed: their hash is kept as an image label.
{
  config,
  lib,
  pkgs,
  vars,
  ...
}: let
  repo = "${vars.projectsDir}/man-page";
  image = "hermes-man-page";
  label = "hermes.src-hash";
in
  lib.mkIf vars.hermesAgentEnable {
    systemd.services.hermes-man-page-image = {
      description = "Build the hermes-man-page image when its sources change";
      after = ["docker.service"];
      requires = ["docker.service"];
      wantedBy = ["multi-user.target"];
      unitConfig.ConditionPathExists = ["${repo}/Dockerfile" "${repo}/lookup.sh"];
      path = [config.virtualisation.docker.package pkgs.coreutils];
      serviceConfig = {
        Type = "oneshot";
        # The first build reinstalls Debian's base packages to get their pages.
        TimeoutStartSec = "30min";
      };
      script = ''
        hash="$(cat ${repo}/Dockerfile ${repo}/lookup.sh | sha256sum | cut -d' ' -f1)"
        current="$(docker image inspect -f '{{index .Config.Labels "${label}"}}' ${image} 2>/dev/null || true)"
        if [ "$current" = "$hash" ]; then
          echo "${image} is up to date"
          exit 0
        fi
        docker build --label "${label}=$hash" -t ${image} ${repo}
      '';
    };

    # install.sh's git pull rewrites these; rebuild without waiting for a reboot.
    systemd.paths.hermes-man-page-image = {
      wantedBy = ["multi-user.target"];
      pathConfig.PathChanged = ["${repo}/Dockerfile" "${repo}/lookup.sh"];
    };
  }
