{
  config,
  pkgs,
  lib,
  vars,
  ...
}: let
  # OrcaSlicer's setup wizard (WebKitGTK) draws only a gray window with the
  # NVIDIA driver unless the DMA-BUF renderer is off.
  wrapped = lib.optionalAttrs vars.nvidiaEnable {
    orca-slicer = pkgs.symlinkJoin {
      name = "orca-slicer";
      paths = [pkgs.orca-slicer];
      nativeBuildInputs = [pkgs.makeWrapper];
      postBuild = ''
        wrapProgram $out/bin/orca-slicer --set WEBKIT_DISABLE_DMABUF_RENDERER 1
      '';
    };
  };
in {
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-generations +2";
  };
  nix.settings.auto-optimise-store = true;
  # The weekly timer alone let CI builds fill mnemosyne's 24 GB root between runs.
  nix.settings.min-free = 2 * 1024 * 1024 * 1024;
  nix.settings.max-free = 6 * 1024 * 1024 * 1024;
  services.journald.extraConfig = "SystemMaxUse=300M";

  environment.systemPackages = with pkgs;
    [
      vim
      git
      gh
      wget
      htop
      btop
      ncdu
      jq
      tmux
      restic
      ffmpeg
      docker-compose
      nodejs
    ]
    ++ lib.optionals (vars.ytdlpEnable or false) [
      yt-dlp
    ]
    ++ map (name: wrapped.${name} or pkgs.${name}) (vars.extraPackages or []);

  # Claude Code (claudeEnable), the herdr desktop app (herdrEnable) and
  # Hermes Agent (hermesAgentEnable, with its uv-managed Python and Node)
  # come from upstream installers in scripts/post-install.sh as prebuilt
  # binaries in ~/.local or ~/.hermes; nix-ld lets them run on NixOS.
  programs.nix-ld.enable = lib.mkIf (vars.claudeEnable || vars.herdrEnable || vars.hermesAgentEnable) true;

  # herdr is a GPUI app: X11/Wayland, Vulkan and fonts are linked or dlopened.
  programs.nix-ld.libraries = lib.mkIf vars.herdrEnable (
    with pkgs; [
      stdenv.cc.cc.lib
      zlib
      openssl
      libxkbcommon
      libxcb
      libx11
      libxcursor
      libxi
      libxrandr
      wayland
      vulkan-loader
      fontconfig
      freetype
    ]
  );
  hardware.graphics.enable = lib.mkIf vars.herdrEnable true;
  fonts.enableDefaultPackages = lib.mkIf vars.herdrEnable true;
}
