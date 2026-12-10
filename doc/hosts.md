# Multi-host setup

## How it works
`flake.nix` reads every subdirectory of `nixOS/hosts/` and builds a `nixosConfigurations.<name>` for each one, automatically — there's no list to maintain by hand. Each host's final config is `hosts/defaults.nix` merged with that host's own `hosts/<name>/vars.nix`, with the host's own values winning on conflict.

Current hosts:

| Host | targetType | Services | Project repos |
|---|---|---|---|
| `mnemosyne` | `real` | Jellyfin, Immich (:2283, library on the media drive), Forgejo (:3000, data on the media drive), SFTP, Homepage dashboard (:8082), Dockhand (Docker UI, :3006) | `transmission-webUi`, `yt-dlp-webUi`, `git-dashboard` (:3004), `backup-health` (:3005) |
| `hermes` | `wsl` | — (Transmission + yt-dlp-API run from its project repos) | `transmission-API` (runs Transmission + its API), `yt-dlp-API` |
| `athena` | `real` | Ollama + Open WebUI (local AI), SearXNG, n8n (Docker), openwebui-usage (Docker) | — |
| `janus` | `real` | None — the Hyprland desktop client (`desktopEnable = true`): browser + SSH into the rest over Tailscale | — |
| `echo` | `real` | Steam — second Hyprland desktop client, like `janus` without NVIDIA (placeholder `hardware-configuration.nix`) | — |

## Installing/updating a specific host
```bash
cd ~/dotFiles
./scripts/install.sh mnemosyne        # or hermes, or athena
```
Omit the argument for an interactive menu instead. This copies the whole `nixOS/` tree into `/etc/nixos` (every host's files need to exist for the flake to evaluate at all, even though only one host actually gets built) and clones that host's `projectRepos`.

Then, on that machine:
```bash
sudo nixos-rebuild switch --flake /etc/nixos#mnemosyne
```
(swap in whichever host you're actually on)

`rebuild` (the shell alias from `home.nix`) still works without needing the host name explicitly — `nixos-rebuild` auto-detects it from the machine's own current hostname.

## Adding a new host
1. Create `nixOS/hosts/<name>/vars.nix`:
   ```nix
   {
     hostname = "yourhostname";
     username = "youruser";
     gitEmail = "you@yourhostname.local";
     targetType = "real"; # or "wsl"

     jellyfinEnable = false;
     immichEnable = false;
     obsidianEnable = false;
     gitServerEnable = false;
     aiEnable = false;
     sftpEnable = false;
     n8nEnable = false;
     homepageEnable = false;
     dockhandEnable = false;
     desktopEnable = false;

     projectRepos = [ ];
   }
   ```
2. If `targetType = "real"`, also add `nixOS/hosts/<name>/hardware-configuration.nix` — a placeholder until you run `nixos-generate-config` on that actual machine (see [deploy-real-machine.md](./deploy-real-machine.md)). WSL hosts don't need this file at all.
3. Only override what's actually different from `hosts/defaults.nix` — you don't need to repeat `mediaDir`, `sftpDir`, timezone, etc. unless this host genuinely needs something different.
4. `./scripts/install.sh <name>` on that machine, then the usual `nixos-rebuild switch --flake /etc/nixos#<name>`.

## Service toggles
Each host's `vars.nix` sets these directly — no interactive prompting, no shared on/off switch affecting every machine:
```nix
jellyfinEnable = true | false;
immichEnable = true | false;     # Immich photos and videos on :2283 (common/immich.nix)
obsidianEnable = true | false;   # CouchDB backend for Obsidian Self-hosted LiveSync
gitServerEnable = true | false;  # Forgejo
aiEnable = true | false;         # Ollama + Open WebUI, see common/ai.nix
sftpEnable = true | false;       # chrooted upload account, see common/sftp.nix
n8nEnable = true | false;        # workflow automation, see common/n8n.nix
homepageEnable = true | false;   # fleet dashboard on :8082, see common/homepage.nix
# homepageObsUrl = "https://janus.<tailnet>.ts.net/control/dashboard.html";  # optional: OBS control panel tile in a janus group
dockhandEnable = true | false;   # Dockhand Docker UI on :3006, see common/dockhand.nix
desktopEnable = true | false;    # Hyprland desktop, see common/desktop.nix + home-desktop.nix
nvidiaEnable = true | false;     # NVIDIA driver, see common/nvidia.nix
gamingEnable = true | false;     # Steam + Proton, see common/gaming.nix
metricsEnable = true | false;    # node-exporter on :9100 (tailnet only) for the bar's constellation, and lets the main user start/restart services and read their logs without sudo (its Services list), see common/metrics.nix
shareEnable = true | false;      # read-only file share on :8788 (tailnet only) for the screenshot studio's Upload, see common/share.nix
quickshellGreeterEnable = true | false; # desktop hosts: Quickshell login screen (greetd + cage, nixOS/greeter/) instead of SDDM, see common/greeter.nix
# shareDir = "/data/share";      # if shareEnable: where uploads land (scp as the main user)
herdrEnable = true | false;      # optional (default false): herdr desktop app, installed by post-install.sh into ~/.local (nix-ld + graphics on)
                                 # herdr-core (hc) is installed by post-install.sh on every host, toggle or not
                                 # herdrEnable also copies dotfiles/herdr/config.toml (Catppuccin Mocha theme) to ~/.config/herdr
                                 # and dotfiles/herdr-app (Catppuccin Mocha app theme) to ~/.config/herdr-app
claudeEnable = true | false;     # optional (default true): Claude Code, installed by post-install.sh (claude.ai/install.sh) into ~/.local/bin, self-updating (nix-ld on)
hermesAgentEnable = true | false; # optional (default false): Nous Research Hermes Agent, installed by post-install.sh into ~/.hermes (nix-ld on)
vaultGardenerEnable = true | false; # optional (default false): vault-gardener: Telegram bot, web page on :3010 and weekly run (common/vault-gardener.nix); its repo goes in projectRepos
vaultGardenerSchedule = "Mon *-*-* 07:00:00"; # optional: systemd OnCalendar for the weekly run
vaultGardenerSource = "http://mnemosyne:3000/<user>/Vault"; # optional: the vault repo it clones and pushes to
vaultGardenerModel = "qwen3:14b"; # optional: an Ollama model listed in aiModels
vaultGardenerYtdlpUrl = "http://<host>:3003"; # optional: yt-dlp-API, for video details and transcripts when a YouTube link is clipped
```
`common/backups.nix`'s restic paths are conditional on these too — a host with `jellyfinEnable = false` won't try backing up `jellyfinDataDir`, since it wouldn't exist there anyway.

## Immich (mnemosyne)
`common/immich.nix` runs Immich 3 on `:2283`. NixOS 26.05 only has Immich 2.x, which is end-of-life and marked insecure, so the package and its matching NixOS module both come from the `nixpkgs-unstable` flake input until the 26.11 upgrade; then drop the input and the module swap. It's reachable over the tailnet only. It listens on every interface, and only `tailscale0` is trusted. It brings its own PostgreSQL and Redis, plus the machine-learning service for face recognition and smart search, which runs on the CPU. Immich's own storage (uploads, thumbnails, transcodes) is `<mediaDir>/immich` (`/data/media/immich`, `0700 immich`), so the daily restic backup covers it. Immich also dumps its database into `<library>/backups` every night, which makes the backup restorable without copying PostgreSQL's own files. `immich-server` won't start if the media drive isn't mounted, rather than filling the root disk.

Immich never imports files placed in its storage folder. To show the photos already in `/data/media/Photo` (shared with Jellyfin and SFTP), add that folder as an External Library: Administration → External Libraries → Create, import path `/data/media/Photo`, then scan. Immich only reads it. The `immich` user is in the `media` group for this.

Immich records its storage folders on first start and refuses to start if they move. To move them, stop `immich-server` and move the `encoded-video`, `thumbs`, `upload`, `backups`, `library` and `profile` folders (each holds a `.immich` marker) to the new location before deploying. If assets exist, their stored paths also need rewriting.

On first visit, `http://mnemosyne:2283` asks you to create the admin account. Phones use the Immich app with the same address, through Tailscale.

## Project repos per host
```nix
projectRepos = [
  "http://mnemosyne:3000/enexolgort/transmission-webUi"
];
```
`install.sh` clones each of these into `projectsDir` (read only from `hosts/defaults.nix`, so a per-host override is ignored; default `/data/projects`) — only for the host you're actually installing, not every host's repos on every machine. A repo with a Compose file is then (re)built and started with `docker compose up -d --build`; one without is only cloned or pulled.

## Local AI (athena) specifically
`common/ai.nix` enables `services.ollama` (the model runner, port `11434`) and `services.open-webui` (the ChatGPT-style frontend for it, default port `8080`) — both real, existing NixOS modules, not something built from scratch. Reachable at `http://<tailscale-ip>:8080` once `aiEnable = true` and rebuilt.

The inference backend comes from the host's `aiBackend` var: `"cpu"` (the default), `"vulkan"`, `"rocm"` or `"cuda"`, which picks `pkgs.ollama-<backend>`. Any GPU backend also turns on `hardware.graphics`. `athena` (AMD BC-250) uses `"vulkan"`, because ROCm doesn't support its gfx1013 GPU.

Open WebUI is unfree in nixpkgs, so the binary cache never has it and every rebuild that bumps it compiles it locally. That frontend build needs more RAM than athena has, because the BC-250 shares its 16 GB with the GPU. athena sets `swapfileGB = 16`, which makes `configuration.nix` add `/var/lib/swapfile`; any real host can set it.

The default model is `qwen3.5:9b`, about 6 GiB on the GPU with the 64K context athena sets in `OLLAMA_CONTEXT_LENGTH` (Hermes Agent requires at least 64K). The BC-250 maps GPU memory from system RAM through TTM, which caps it at about 7.4 GiB unless `ttm.pages_limit` is raised. athena therefore sets `kernelParams = [ "ttm.pages_limit=4194304" ]` (16 GiB), which needs a reboot to take effect. Through `aiEnvironment`, it sets `OLLAMA_IGPU_ENABLE=1` (Ollama otherwise classifies the BC-250 as an integrated GPU and falls back to CPU), keeps a single model loaded and uses a q8_0 KV cache with flash attention. Models plus KV cache much above ~13 GiB don't fit: `qwen3:14b` (~9 GiB, also pulled on athena) does, while `gpt-oss:20b` is borderline. With `OLLAMA_MAX_LOADED_MODELS=1`, switching models unloads the other. For GPU load, athena adds `amdgpu_top` through the optional `extraPackages` var (nixpkgs attribute names), since btop needs ROCm to see AMD GPUs.

athena also sets `bc250Enable = true`, which loads the [bc250-nixos](https://github.com/TesseractCat/bc250-nixos) module (`common/bc250.nix`): nct6687 sensors, the cyan-skillfish GPU governor, zswap, and the CPU core unlock (6c/12t to 8c/16t). The unlock runs in the initrd and reboots once on every cold boot; add `bc250.nocoreunlock` to the kernel command line at the boot menu to skip it for one boot. Stress-test the two extra cores before relying on them.

n8n on athena runs a locally built `n8n-custom:latest` image instead of the upstream one, because it sets optional vars (`common/n8n.nix`). `n8nNpmPackages` installs npm packages globally in the image and allows them in the Code node through `NODE_FUNCTION_ALLOW_EXTERNAL`. `n8nCommunityNodes` installs pinned community node packages (athena: `n8n-nodes-forgejo@0.2.0`, a Forgejo node and credential) into `/opt/n8n-community-nodes` and loads them through `N8N_CUSTOM_EXTENSIONS`, so they're part of the image rather than installed from n8n's UI; peer dependencies are skipped because n8n provides `n8n-workflow` itself. In the editor the node is listed as *Forgejo*; create a *Forgejo API* credential with a token from Forgejo (Settings → Applications). `n8nCatppuccin = true` links `common/n8n-catppuccin-mocha.css` into the editor; it only restyles n8n's dark theme, so pick *Dark* under Settings → Personal → Theme. The `n8n-image` service rebuilds the image before `docker-n8n` starts, and Docker's cache skips the rebuild when nothing changed. The Execute Command node is on for every n8n host (`NODES_EXCLUDE = "[]"`). `n8nPublicUrl` (athena) makes webhooks reachable from the internet: it sets `WEBHOOK_URL` and the `n8n-funnel` service publishes only `/webhook` and `/webhook-test` through Tailscale Funnel (the host needs the `funnel` attribute in the tailnet policy); the editor stays on the tailnet.

`n8n/workflows/host-health.json` is a fleet health check for n8n. Import it in the editor (Workflows → Import from File) and activate it. Every 15 minutes it probes every host over the tailnet: SSH, plus each service `scripts/test-all-services.sh` covers, along with Forgejo's `/api/healthz`, SearXNG and openwebui-usage. It uses the Code node's `net`/`http` built-ins. janus and echo are only SSH-checked and marked optional, so if they're off they show up as offline but never raise an alert. To get alerts, set `webhookUrl` in the *Config* node (for example an ntfy topic URL). The message is POSTed as `text/plain` only when the set of failing checks changes, so you get one alert when a check fails and one when it recovers. To add a host or service, edit the `checks` list in the *Check all hosts* node and in the JSON file.

### CI (Forgejo Actions on mnemosyne)

The repo's CI is `.forgejo/workflows/ci.yml`: on every push and pull request it runs the formatting and lint check (alejandra, deadnix and statix from `nixOS/treefmt.nix`), builds every `targetType = "wsl"` host, and runs shellcheck on `scripts/`. mnemosyne runs the jobs with `forgejoRunnerEnable = true` (`common/forgejo-runner.nix`): a `forgejo-runner` registered with the `native:host` label, so jobs run directly on mnemosyne with its Nix daemon and store. It also has a `docker` label (`node:20-bookworm` image) for other repos whose jobs expect a container (bacon-buddy). Those containers use host networking, so they resolve the tailnet name in Forgejo's `ROOT_URL` and reach the runner's cache server. The module also sets Forgejo's `[actions] ENABLED = true`.

The runner registers with a token that stays out of the repo and the Nix store. Before the runner first starts, the `forgejo-runner-token` service creates a global token with `forgejo forgejo-cli actions generate-runner-token` and writes it to `/var/lib/forgejo-runner/token.env`; a different path can be set with `forgejoRunnerTokenFile`. The service runs as the forgejo user with Forgejo's own credentials, and only when that file is missing, so an existing token is never replaced. After registering, the runner keeps its credentials in `/var/lib/gitea-runner/homelab/.runner`.

Setting it up is the usual deploy on mnemosyne:

```bash
cd ~/dotFiles && git pull
./scripts/install.sh mnemosyne
sudo nixos-rebuild switch --flake /etc/nixos#mnemosyne
systemctl status forgejo-runner-token gitea-runner-homelab
```

The runner should then show as idle under Site Administration → Actions → Runners, and each push shows its run in the repo's *Actions* tab. If the repo has no *Actions* tab, turn Actions on under the repo's Settings → Units. To register again from scratch, delete the runner in that list, then run `sudo rm -r /var/lib/forgejo-runner/token.env /var/lib/gitea-runner/homelab` and `sudo systemctl restart gitea-runner-homelab`.

Open WebUI on athena sets `openWebuiCatppuccin = true` (`common/ai.nix`). Open WebUI links `/static/custom.css` on every page but wipes its static directory on each start, so the `open-webui-theme` service writes `common/open-webui-catppuccin-mocha.css` there once the server answers `/health`, and reruns whenever Open WebUI restarts. Like the n8n theme, it only restyles the Dark theme (Settings → General → Theme).

Every `aiEnable` host also runs SearXNG on `:8888` (`common/searx.nix`), a self-hosted metasearch engine with its JSON API on, for web search from Open WebUI and n8n agents. Its secret key is generated on first boot into `/var/lib/searx/secret.env`. Open WebUI gets `WEB_SEARCH_ENGINE=searxng` and `SEARXNG_QUERY_URL`, but those env vars only seed its stored config: on an existing install, turn web search on once under Admin → Settings → Web Search. In n8n, point the SearXNG tool (or an HTTP Request) at `http://127.0.0.1:8888`; n8n uses host networking.

athena's `projectRepos` has [openwebui-usage](http://mnemosyne:3000/enexolgort/openwebui-usage), a dashboard on `:3007` that graphs token usage over time from Open WebUI's database (Ollama itself keeps no history). `install.sh` clones it into `/data/projects` and starts it with Docker Compose; it mounts Open WebUI's data directory read-only. The *AI usage* tile on Homepage shows its last-24-hour totals.

athena sets `hermesAgentEnable = true`: `post-install.sh` runs [Hermes Agent](https://github.com/NousResearch/hermes-agent)'s installer non-interactively, without its Chromium browser or computer-use driver. Configure it once with `hermes setup`: custom endpoint `http://127.0.0.1:11434/v1`, no API key, context length `65536` (it rejects models under 64K, and Ollama's `/api/show` reports the model's maximum, not the configured context). `hermes gateway setup` connects it to Telegram, Discord and other chat apps. It runs commands as your user on athena.

### vault-gardener (athena)
athena sets `vaultGardenerEnable = true`: `common/vault-gardener.nix` runs [vault-gardener](http://mnemosyne:3000/enexolgort/vault-gardener), which keeps the Obsidian vault tidy and edits it on request, with every change approved first, on Telegram or on its web page. `install.sh` clones it from `projectRepos` into `/data/projects/vault-gardener`; it needs nothing beyond the system Python and git (the page is built into the repo). Two units:

- `vault-gardener-bot`: the Telegram bot and the web page on `:3010` (tailnet only, like every service here: http://athena:3010), always on (`Restart=always`). Telegram and the page share the same state: answer in either.
- `vault-gardener-run`, started by its timer every Monday at 07:00 (`vaultGardenerSchedule`, a systemd `OnCalendar`; `Persistent`, so a run missed while athena was off starts at the next boot). Its recap waits in Telegram.

Settings are generated into `/etc/vault-gardener/config.toml`: the vault repo (`vaultGardenerSource`, by default the user's `Vault` on mnemosyne), the gardener's own clone in `~/.cache/vault-gardener/vault`, Ollama on `127.0.0.1:11434` with `qwen3:14b` (`vaultGardenerModel`, which must be in `aiModels`) at a 16K context, and the yt-dlp-API on hermes (`vaultGardenerYtdlpUrl`) for clipping YouTube links. Each model answer adds a line to `~/.local/state/vault-gardener/usage.jsonl`, which openwebui-usage reads for the *AI usage* dashboard. The page's Settings save changes to `~/.config/vault-gardener/overrides.toml` on top of that file (jobs, model, expiry…; never secrets or paths); the schedule stays here in the dotfiles. Both units start only once the repo and two secret files exist; create them once, outside the repo and the Nix store:

```bash
mkdir -p ~/.config/vault-gardener && chmod 700 ~/.config/vault-gardener
# The bot's token (from @BotFather) and the one chat it answers.
printf 'TELEGRAM_BOT_TOKEN=%s\nTELEGRAM_CHAT_ID=%s\n' '<token>' '<chat id>' > ~/.config/vault-gardener/telegram.env
# A Forgejo token with write access to the vault repo (Settings → Applications), for pushing accepted changes.
printf 'http://%s:%s@mnemosyne:3000\n' '<user>' '<token>' > ~/.config/vault-gardener/git-credentials
chmod 600 ~/.config/vault-gardener/*
sudo systemctl start vault-gardener-bot   # or rebuild; it also starts at boot
```

mnemosyne's Homepage has a *Vault gardener* tile in athena's group: it links to the gardener's web page (http://athena:3010) and its widget reads `/api/summary` (what's waiting for you, the next run, notes to fix, the model's state).

Only one process may poll a bot token, so stop any other copy of the bot first. Check it with `systemctl status vault-gardener-bot` and `journalctl -u vault-gardener-bot`; send it `/garden` (or press Run now on the page) to run now. `systemctl list-timers vault-gardener-run` shows the next scheduled run. After updating the repo (`install.sh`, or `git pull` in `/data/projects/vault-gardener`), `sudo systemctl restart vault-gardener-bot`: the service doesn't reload code on its own.

## Desktop (`desktopEnable`) specifically
Only `janus` and `echo` set `desktopEnable = true` — this describes what the toggle does on any host that turns it on.

`common/desktop.nix` enables `programs.hyprland` — which, per the official Hyprland-on-NixOS wiki, already handles polkit, the XDG desktop portal, graphics drivers, fonts, dconf, and XWayland on its own. SDDM is the login screen.

Your Hyprland config lives in `hypr/` at the repo root — your own, not an external clone — and `scripts/post-install.sh` copies it into `~/.config/hypr` the exact same way it already deploys `doom/` into `~/.config/doom`. Only runs for hosts with `desktopEnable = true`. Safe to re-run any time; it's a plain overwrite copy, same as Doom's.

Also configured: PipeWire audio (`security.rtkit.enable`, `services.pipewire` with ALSA/PulseAudio-compat/WirePlumber), the standard Hyprland companions (Quickshell for the bar, menus, launcher, OSD and power menu, `rofi` as their fallback, `kitty`, `hyprlock`, `hyprpaper`, notifications in the bar, `grim`/`slurp` for screenshots, `cliphist`, `pavucontrol`, `brightnessctl`, `playerctl`, `solaar` (Logitech mice/keyboards, started hidden in the tray), `btop`, `cava`, `nwg-look`), Dolphin as the file manager, Gwenview for images and tev for `.exr`/HDR, zathura for PDFs (and EPUB/DjVu; `dotfiles/zathura`, coloured by the theme switcher), LazyVim (official starter template, cloned into `~/.config/nvim` via a home-manager activation script — fine to stay activation-script-based since it doesn't depend on any external repo whose format might change), Firefox, Obsidian (the desktop client, not the sync backend — no host currently runs the CouchDB sync backend), Spotify (Spicetify-patched so it follows the theme, `nixOS/spotify`), FileZilla (SFTP client, e.g. for mnemosyne's SFTP upload).

Boot shows a Catppuccin Mocha Plymouth splash with quiet kernel output; the initrd can't follow the theme switcher. The bar plays KDE's Ocean sounds (`quickshell/Sound.qml`) for notifications (an alarm for Pomodoro and reminders, a warning for critical ones), volume changes and plugging or unplugging power, never while live on stream.

Desktop plumbing on top of that: Bluetooth (BlueZ + `blueman`), `hyprpolkitagent` (polkit auth prompts — `programs.hyprland` enables polkit but no agent), `hypridle` (dim → lock → screen off → suspend, `dotfiles/hypr/hypridle.conf`), `upower`, `libnotify`, `nm-connection-editor`, and the user added to the `networkmanager`/`video` groups so WiFi and backlight changes don't need a password.

The controllers, all reachable from the bar and from a shortcut (see [hyprland-keybinds.md](./hyprland-keybinds.md)):
- **WiFi** — the bar's network module (icon only; hover for the network name); click opens `hypr/scripts/wifi-menu.sh` (a network picker in the bar's menu over `nmcli`, prompts for the password on new secured networks), right-click opens `nm-connection-editor`.
- **Audio** — the bar's volume module; scroll = ±5%, right-click = mute, click = sliders for speakers and mic (with a button for `pavucontrol`). Media/volume/mic-mute hardware keys go through `wpctl`/`playerctl`.
- **Bluetooth** — the bar's bluetooth module (icon only, plus headphone battery; hover for device names); click opens `hypr/scripts/bluetooth-menu.sh`, right-click turns the adapter on/off. `blueman-applet` still runs as the pairing agent, with its tray icon turned off. WirePlumber only takes the sending side of Bluetooth audio (`bluez5.roles` without `a2dp_sink`/`hfp_hf`): headphones that also advertise Audio Source would otherwise connect as an input with no output. A phone can't stream audio to a desktop host. AAC is left out of the codec list (`bluez5.codecs`): Rêve gris connects with it but plays silence, so it falls back to SBC.
- **Launcher / menus** — `Super + D` lists the installed apps in the bar's menu (`rofi -show drun` when the bar isn't running). Every other picker (clipboard, opacity, WiFi, SSH, services, OBS scenes, screen timeout and position, shortcuts) is the bar's own menu; wallpapers (`Super + W`) and themes (`Super + T`) get carousels of their own: `quickshell/Menu.qml`, called through `quickshell/scripts/qmenu.sh`, a `rofi -dmenu` stand-in that falls back to rofi when the bar isn't running (see [hyprland-keybinds.md](./hyprland-keybinds.md#menus)).
- **Screen timeout** — `Super + Shift + L` opens `hypr/scripts/screen-timeout-menu.sh`: pick 1–30 min, it rewrites the screen-off `timeout` in `~/.config/hypr/hypridle.conf` and restarts hypridle. Dim, lock and suspend keep their times; suspend at 30 min still ends any wait. Re-running `post-install.sh` copies the tracked config back (5.5 min).
- **Theme** — `Super + T` opens `hypr/scripts/theme-menu.sh`: Catppuccin Mocha (default), Catppuccin Latte (light), Rosé Pine Main, Moon or Dawn (light), or Tokyo Night. `hypr/scripts/theme-apply.sh` does the work:
  - Each palette is a file in `dotfiles/hypr/themes/<name>.theme`, using Catppuccin's colour names (`base`, `surface0`, `mauve`…) so every config keeps them; other themes map their colours onto those names. Add a theme by adding a file.
  - Colour-bearing configs are `*.tmpl` templates (Quickshell `Theme.qml`, rofi `colors.rasi`, kitty `theme.conf`, btop `palette.theme`, hyprlock). The script fills `{{slot}}` with `#rrggbb`, `{{slot:hex}}` with `rrggbb` and `{{slot:rgb}}` with `r, g, b`, writing the file next to its template.
  - Dolphin and other Qt/KDE apps get `~/.config/kdeglobals`, rendered from `hypr/themes/kdeglobals.tmpl`. GTK gets the theme's `gtk_theme` (`catppuccin-mocha-mauve-standard`, `catppuccin-latte-mauve-standard`, `rose-pine`, `rose-pine-moon`, `rose-pine-dawn`, `Tokyonight-Dark`, installed by `home-desktop.nix`): the gsettings name for GTK 3, and an `@import` of its CSS in `~/.config/gtk-4.0/gtk.css` for GTK 4. Each theme also names its icon themes (`gtk_icons`, `kde_icons`: Papirus-Light/breeze for Latte and Dawn, the dark ones otherwise) and its `color_scheme` (`prefer-light`/`prefer-dark`), which libadwaita apps follow.
  - Doom gets `~/.config/doom/theme.el` (`catppuccin` with its `doom_flavor`, mocha or latte; `doom-tokyo-night`, or `doom-rose-pine`, `doom-rose-pine-moon` and `doom-rose-pine-dawn` from `dotfiles/doom/themes/`, since doom-themes has no Rosé Pine). herdr's terminal UI gets the `[theme]` name (`terminal` for the Rosé Pine flavours and Latte, which herdr has no preset for, so it follows kitty), and the herdr app its `themes/<name>.json`.
  - The bar (and its OSD, notifications and lock screen; restarted instead when the icon theme changes, which a running bar can't follow), kitty, btop, Dolphin and other KDE apps, GTK 3 apps, a running herdr app and the Emacs daemon reload at once; GTK 4 apps and hyprlock pick it up the next time they open. libadwaita apps (GNOME's own) only follow light/dark.
  - The choice is saved in `~/.local/state/theme`; `post-install.sh` renders the templates with it after copying the configs.

## NVIDIA and gaming (janus)
janus is a hybrid laptop (iGPU + RTX 5070). `common/nvidia.nix` loads the NVIDIA driver with the open kernel modules, which Blackwell cards require. When the host sets `nvidiaPrime`, it also turns on PRIME offload: the iGPU drives the screen and the NVIDIA GPU renders only what you ask it to. Leave `nvidiaPrime` out on a desktop with a single NVIDIA card.

On hybrid laptops (`nvidiaPrime` set) it also runs `nvidia-powerd` (Dynamic Boost), which shifts power from the CPU to the GPU under load. The firmware still sets the ceiling: on janus the GPU only gets its full 100 W with the 240 W charger; on a 100 W USB-C charger it is capped at 50 W (`nvidia-smi -q -d POWER`, "Current Power Limit").

`nvidiaPrime` in `hosts/janus/vars.nix` holds janus's bus IDs: the AMD iGPU (`amdgpuBusId`) and the RTX 5070 (`nvidiaBusId`). For another hybrid laptop, run `lspci | grep -E "VGA|3D"` and convert each address to decimal `PCI:bus:device:function`: `lspci` prints the bus in hex, so `c1:00.0` becomes `PCI:193:0:0`. Use `intelBusId` instead of `amdgpuBusId` on an Intel CPU.

- Run any app on the NVIDIA GPU with `nvidia-offload <app>`, e.g. `nvidia-offload blender`.
- On `nvidiaEnable` hosts Blender is built with `cudaSupport`, so Cycles can render on the GPU: pick OptiX (or CUDA) under Preferences → System → Cycles Render Devices, then set the scene's Device to GPU Compute.
- `common/gaming.nix` enables Steam with Valve's Proton built in, adds GE-Proton (`proton-ge-bin`), and enables `gamemode`. On a PRIME host, Steam starts with the offload variables set, so its games render on the NVIDIA GPU without per-game launch options. Pick GE-Proton per game under Properties → Compatibility.
- janus also installs Godot, OrcaSlicer (3D-printer slicer), the Zed editor and BeeRef (reference image board; PureRef's nixpkgs package breaks whenever pureref.com ships a new build) through `extraPackages`. Since they aren't launched by Steam, run them with `nvidia-offload godot` / `nvidia-offload orca-slicer` / `nvidia-offload zeditor` to use the NVIDIA GPU. On NVIDIA hosts OrcaSlicer is wrapped with `WEBKIT_DISABLE_DMABUF_RENDERER=1` (`common/packages.nix`); without it the setup wizard is a blank gray window. The Modrinth App comes from Flathub instead (`flatpakApps`, `common/flatpak.nix`): the nixpkgs build isn't cached and its source build times out fetching npm packages. A `flatpak-apps` service installs or updates the listed apps at boot and after each rebuild; run it with `nvidia-offload flatpak run com.modrinth.ModrinthApp`.
- echo installs Godot and OrcaSlicer through `extraPackages` too (no NVIDIA there, so just run `godot` / `orca-slicer`).

The bar is Quickshell (`dotfiles/quickshell/`, see [hyprland-keybinds.md](./hyprland-keybinds.md#bar-quickshell)). It reads most things straight from the system instead of polling commands: Hyprland IPC for workspaces, NetworkManager, BlueZ, PipeWire, UPower (battery, hidden on machines without one, and power-profiles-daemon: click cycles performance → balanced → power saver; `powerprofilesctl set <profile>` from a shell) and the system tray. Weather and fleet status come from `quickshell/scripts/weather.sh` and `fleet-status.sh`, which print one JSON line each. nm-applet's autostart is hidden (`home-desktop.nix`): its tray icon duplicated the bar's network module, and `nm-connection-editor` from the same package is still installed.

Dolphin finds apps (double-click, "Open with") through `~/.config/menus/applications.menu`, which `home-desktop.nix` writes because only Plasma ships one (NixOS/nixpkgs#409986).

[← back to overview](./overview.md)