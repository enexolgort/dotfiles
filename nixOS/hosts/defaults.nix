# Shared values; each hosts/<name>/vars.nix is merged on top. Service-specific
# values belong in the vars.nix of the host that enables the service.
{
  system = "x86_64-linux";

  timeZone = "Europe/Paris";
  locale = "en_US.UTF-8";
  keyMap = "fr"; # AZERTY. Use "be" for Belgian AZERTY, "us" for QWERTY

  initialPassword = "changeme";

  # Public keys allowed to SSH in as the main user on every host
  # (key-only logins are what herdr's `hc machine add` needs).
  sshAuthorizedKeys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIPfCPT1zuWITFVKSAOmkLAr4wpXkHLDxzNUVptgI88lf sftp-laptop" # Windows desktop-nd37gjk
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAII1Deytu7/yjgFnYM27B46Ddzs21a9ngaJLggaz4TD+t enexolgort@janus" # janus
  ];

  mediaDir = "/data/media";
  projectsDir = "/data/projects"; # install.sh clones projectRepos here
  gitDataDir = "/var/lib/forgejo";
  jellyfinDataDir = "/var/lib/jellyfin";

  sambaWorkgroup = "WORKGROUP";

  extraMounts = [];

  secretsEnabled = false;

  notifyWebhook = "";

  ytdlpEnable = false;
  herdrEnable = false; # herdr desktop app via its upstream installer (post-install.sh)
  claudeEnable = true; # Claude Code via its native installer (post-install.sh)
  hermesAgentEnable = false; # Nous Research Hermes Agent via its installer (post-install.sh)
  vaultGardenerEnable = false; # vault-gardener: Telegram bot, web page on :3010 and weekly run (common/vault-gardener.nix); repo in projectRepos
  forgejoRunnerEnable = false; # Forgejo Actions runner for this repo's CI; needs gitServerEnable
  bc250Enable = false; # AMD BC-250 board support (common/bc250.nix), real hosts only
  usbipAutoAttach = []; # WSL only: usbipd bus IDs to attach from Windows (wsl-configuration.nix)

  # --- Per-host essentials (every host's own vars.nix MUST set these) ----
  # hostname          = "...";
  # username          = "...";
  # gitEmail          = "...";
  # targetType        = "real" | "wsl";
  # jellyfinEnable    = true | false;
  # immichEnable      = true | false;  # Immich photos on :2283, storage in mediaDir/immich
  # obsidianEnable    = true | false;
  # gitServerEnable   = true | false;
  # aiEnable          = true | false;
  # n8nEnable         = true | false;
  # homepageEnable    = true | false;
  # dockhandEnable    = true | false;  # Docker UI on :3006
  # desktopEnable     = true | false;
  # nvidiaEnable      = true | false;  # NVIDIA driver, real hosts only
  # gamingEnable      = true | false;  # Steam + Proton
  # metricsEnable     = true | false;  # node-exporter on :9100 for the bar's constellation
  # shareEnable       = true | false;  # file share on :8788 for the screenshot studio
  # quickshellGreeterEnable = true | false;  # desktop hosts: Quickshell login screen instead of SDDM
  #
  # --- Real-machine (targetType = "real") hosts only ----------------------
  # bootloader        = "systemd-boot" | "grub";  # grub for legacy BIOS
  # grubDevice        = "/dev/sda";                # if grub
  # sftpEnable        = true | false;
  # projectRepos      = [ "https://..." ... ];
  # swapfileGB        = 16;                        # optional, /var/lib/swapfile
  # kernelParams      = [ "..." ];                 # optional, extra boot.kernelParams
  # extraPackages     = [ "amdgpu_top" ];          # optional, nixpkgs attribute names
  # flatpakApps       = [ "com.modrinth.ModrinthApp" ];  # optional, desktop hosts: Flathub app IDs
  #
  # --- Per-host, only needed if the matching *Enable above is true -------
  # jellyfinDataDir   = "/data/media/jellyfin";           # optional, if jellyfinEnable
  # sftpDir           = "/data/sftp";                    # if sftpEnable
  # sftpPublicKeys    = [ "ssh-ed25519 ..." ];            # if sftpEnable
  # shareDir          = "/data/share";                   # if shareEnable
  # couchdbAdminUser  = "admin";                          # if obsidianEnable
  # couchdbAdminPass  = "...";                            # if obsidianEnable
  # gitAdminUser      = "gituser"; # "admin" is reserved   # if gitServerEnable
  # gitAdminPass      = "...";                            # if gitServerEnable
  # gitDataDir        = "/data/media/forgejo";            # optional, if gitServerEnable
  # forgejoRunnerTokenFile = "/var/lib/forgejo-runner/token.env";  # optional, if forgejoRunnerEnable
  # aiModels          = [ "qwen2.5:0.5b" ];               # if aiEnable
  # aiBackend         = "cpu" | "vulkan" | "rocm" | "cuda";  # optional, if aiEnable (default "cpu")
  # aiEnvironment     = { OLLAMA_... = "..."; };    # optional, if aiEnable
  # openWebuiCatppuccin = true;                     # optional, if aiEnable: Catppuccin Mocha dark theme
  # n8nNpmPackages    = [ "lodash" "axios" ];         # optional, if n8nEnable: npm packages for the Code node
  # n8nCatppuccin     = true;                         # optional, if n8nEnable: Catppuccin Mocha dark theme
  # n8nCommunityNodes = [ "n8n-nodes-forgejo@0.2.0" ];  # optional, if n8nEnable: pinned community node packages
  # n8nPublicUrl      = "https://<host>.<tailnet>.ts.net/";  # optional, if n8nEnable: WEBHOOK_URL + Tailscale Funnel on /webhook only
  # homepageObsUrl    = "https://janus.<tailnet>.ts.net/control/dashboard.html";  # optional, if homepageEnable: OBS control panel tile
  # vaultGardenerSchedule = "Mon *-*-* 07:00:00";  # optional, systemd OnCalendar for the weekly run
  # vaultGardenerSource   = "http://mnemosyne:3000/<user>/Vault";  # optional, the vault repo
  # vaultGardenerModel    = "qwen3:14b";  # optional, an Ollama model in aiModels
  # vaultGardenerYtdlpUrl = "http://<host>:3003";  # optional, yt-dlp-API for clipping YouTube links
  # nvidiaPrime       = { intelBusId = "PCI:0:2:0"; nvidiaBusId = "PCI:1:0:0"; };  # optional, hybrid laptops (amdgpuBusId for AMD)
  # backupEnable      = true | false;
  # backupRepo        = "/mnt/backup/restic-repo";        # if backupEnable
  # backupPassword    = "...";                            # if backupEnable
}
