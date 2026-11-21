{
  hostname = "echo";
  username = "enexolgort";
  gitEmail = "enexolgort@echo.local";
  targetType = "real";
  bootloader = "systemd-boot";

  # Second Hyprland desktop client, like janus but without NVIDIA or Steam.
  jellyfinEnable = false;
  obsidianEnable = false;
  gitServerEnable = false;
  aiEnable = false;
  sftpEnable = false;
  n8nEnable = false;
  homepageEnable = false;
  dockhandEnable = false;
  desktopEnable = true;
  nvidiaEnable = false;
  gamingEnable = false;
  herdrEnable = true;

  extraPackages = ["godot"];

  backupEnable = false;

  projectRepos = [];
}
