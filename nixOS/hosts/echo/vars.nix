{
  hostname = "echo";
  username = "enexolgort";
  gitEmail = "enexolgort@echo.local";
  targetType = "real";
  bootloader = "systemd-boot";

  # Second Hyprland desktop client, like janus but without NVIDIA.
  jellyfinEnable = false;
  immichEnable = false;
  obsidianEnable = false;
  gitServerEnable = false;
  aiEnable = false;
  sftpEnable = false;
  n8nEnable = false;
  homepageEnable = false;
  dockhandEnable = false;
  desktopEnable = true;
  nvidiaEnable = false;
  gamingEnable = true;
  metricsEnable = false;
  shareEnable = false;
  quickshellGreeterEnable = false;
  herdrEnable = true;

  extraPackages = ["godot" "orca-slicer"];

  backupEnable = false;

  projectRepos = [];
}
