{
  hostname = "janus";
  username = "enexolgort";
  gitEmail = "enexolgort@janus.local";
  targetType = "real";
  bootloader = "systemd-boot";

  # Desktop client: no services of its own.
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
  nvidiaEnable = true;
  gamingEnable = true;
  metricsEnable = false;
  shareEnable = false;
  quickshellGreeterEnable = true;
  herdrEnable = true;

  extraPackages = ["godot" "orca-slicer" "zed-editor" "beeref" "cargo" "rustc" "gcc" "rustfmt" "clippy" "rust-analyzer"];
  # The nixpkgs build times out fetching its npm dependencies.
  flatpakApps = ["com.modrinth.ModrinthApp"];

  # lspci prints bus numbers in hex (c1, c2); PRIME wants decimal.
  nvidiaPrime = {
    amdgpuBusId = "PCI:194:0:0";
    nvidiaBusId = "PCI:193:0:0";
  };

  backupEnable = false;

  projectRepos = [];
}
