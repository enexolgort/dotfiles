# Changelog

All notable changes to this repo are documented here, newest first.
Format follows [Keep a Changelog](https://keepachangelog.com/); versioning
follows [SemVer](https://semver.org/), applied to the fleet as a whole:

- **major**: a change that needs manual work on existing machines beyond the
  usual deploy (stays `0` while the setup is still taking shape);
- **minor**: new hosts, services, toggles or desktop features, and breaking
  changes while on `0.x` (flagged under **Breaking**);
- **patch**: fixes only.

Each version is a `vX.Y.Z` tag on its last commit — see "Tagging a release"
at the bottom. Versions before 0.10.0 were reconstructed from the history.

## Unreleased

### Added

- **desktop**: typing `f: words` in the app launcher (`Super+D`) searches Google in a new floating browser window.
- **janus**: Rust toolchain (`cargo`, `rustc`, `gcc`, `rustfmt`, `clippy`, `rust-analyzer`) in `extraPackages`.
- **desktop**: `Super+X` draws on the screen with wayscriber; `Esc` or `Super+X` again closes it.
- **desktop**: `Super+H` opens the keyboard shortcut list (the bar's `?` button).
- **desktop**: zathura as the PDF viewer (and the default for `application/pdf`, instead of Firefox). Its config lives in `dotfiles/zathura`, and the theme switcher fills in its colours from `palette.tmpl`. `Ctrl+R` recolours the page to match.
- **desktop**: the theme switcher also covers Neovim (LazyVim's colorscheme in `nvim/lua/plugins/theme.lua`, and running instances switch live), Zed (a generated `Palette` theme in `zed/themes`, translucent like before), Obsidian (a `palette` snippet in every vault) and cava (`dotfiles/cava/config.tmpl`, a palette gradient).
- **desktop**: Plymouth boot splash (Catppuccin Mocha) and quiet boot output.
- **desktop**: Hyprland animations: windows pop in on a spring and move on one, workspaces slide, the special workspace slides in vertically.
- **desktop**: athena's owl on the clock (`quickshell/Owl.qml`): a theme-coloured owl that follows the cursor with its eyes and reacts to the fleet (alarmed when something is down), athena thinking or speaking, the time (asleep at night), CPU heat, Pomodoro focus, notifications and unlocking, and music: headphones on, bopping to the beat (cava), notes rising, a word about the track. It dresses for the weather and the season (umbrella, scarf, sunglasses; Santa, witch and party hats), flies over the windows to deliver important lines (`quickshell/OwlFlight.qml`), and summarizes files, links or text dropped on it through Ask athena (`scripts/owl-feed.py`; PDFs need `poppler-utils`). Click to pet it, right-click to Ask athena.
- **desktop**: athena's briefing on the wallpaper (`quickshell/Briefing.qml`): an n8n workflow on athena (`doc/n8n-briefing.json`, imported by hand) gathers the weather, open Forgejo issues and PRs and new Jellyfin items, and athena's model sums them up on a frosted card with clickable rows. Fetched once a day and kept across bar restarts; the speaker reads it aloud with Piper (`piper-tts`; `post-install.sh` downloads the voice).
- **desktop**: Ask athena (`Super+I`) has a personality: an owl persona prompt, an owl icon that reacts to thinking, answering, idling and errors, rotating greetings and status lines, answer stats (tokens, tok/s, time), a slide-in entrance and a chime when an answer finishes while hidden.
- **desktop**: event sounds from KDE's Ocean theme (`quickshell/Sound.qml`): notifications, Pomodoro and reminders, critical alerts, volume changes and power plug/unplug; silent while live.
- **all hosts**: fastfetch replaces neowofetch as the shell greeting, in ANSI colours like the prompt.
- **all hosts**: terminal rice in `home.nix`: a two-line Starship prompt (NixOS logo, path, git, nix-shell, command time; user and host only over SSH), eza for `ls`/`ll`/`la`/`lt` with icons and git status, bat, fzf (`Ctrl+R`, `Ctrl+T`, `Alt+C`) and zoxide (`z`, `zi`), and a longer, deduplicated bash history. All of them use ANSI colours, so they follow the theme. kitty gets a cursor trail, roomier padding and line height, and numbered tabs.
- **desktop**: Spotify follows the theme. `nixOS/spotify/package.nix` patches it with Spicetify at build time and links its `colors.css` to `~/.local/state/spotify-theme/colors.css`, which `theme-apply.sh` renders from `hypr/themes/spotify.css.tmpl`; a script injected into Spotify reloads the stylesheet when the file changes. If Spicetify can't patch a new Spotify, the build keeps it stock.
- **desktop**: Discord follows the theme. It is now the Vencord build (`discord.override {withVencord = true;}`, with Vencord pinned to 1.15.21 in `common/desktop.nix`: the locked nixpkgs' 1.15.13 leaves the current Discord on a blank window), and `theme-apply.sh` renders `hypr/themes/discord.css.tmpl` into Vencord's `quickCss.css`, which recolours a running Discord live.
- **desktop**: nine Quickshell widgets:
  - **fleet constellation**: clicking the bar's fleet count opens a star map of the Linux tailnet hosts seen in the last week around this one. Each host glows with its Homepage health, its services orbit it as green/red moons, its link carries particles in step with its tailnet traffic (dashed when relayed), and this host breathes at its CPU load. Click a host for its services; middle-click the count for Homepage.
  - **backup heartbeat** along the bottom edge of the bar: one beat per restic snapshot over the past week, flat and red once the last one is over 26 h old. backup-health only reports the last snapshot, so `quickshell/scripts/backup-beats.sh` remembers each one; the trace fills in over the first week.
  - **stream cockpit** on `Super + Shift + G` instead of the browser dashboard (see `doc/hyprland-keybinds.md`). `obs-stream.mjs` gains a `scene` command and writes `cockpit.json` and, while the cockpit is open, `levels.json`.
  - **wallpaper clock**: a large clock and date on a frosted glass pane (a blur layer rule in `hypr/rules.lua`), on the desktop layer of each screen. Its colour follows the time of day within the theme; it dims behind windows and hides under a fullscreen one.
  - **theme carousel**: `Super + T` shows one card per theme, a small desktop in its palette, and the picker takes the selected palette as you move. The old menu stays as the fallback.
  - **wallpaper carousel**: `Super + W` shows a card per wallpaper and previews the selected one full screen; Enter applies it. `wallpaper-menu.sh` gains `--list` and `--set`; the thumbnail grid stays as the fallback.
  - **now playing**: a pill in the bar's centre for any MPRIS player, with spinning cover art, a small visualiser (cava) and the cover's colour; click for the full card (cover, visualiser, seek bar, controls).
  - **Ask athena** on `Super + I` / `Super + Shift + I` (see `doc/hyprland-keybinds.md`). Added to the OBS privacy cover.
  - **vault inbox**: a sprout with a count in the bar while vault-gardener waits for you; its popup accepts or rejects run groups and request previews.
- **desktop**: the fleet constellation grows (`quickshell/Fleet.qml`, `scripts/fleet-activity.sh`, `scripts/fleet-ping.sh`):
  - hosts and their services float as a graph like Obsidian's, and can be dragged;
  - link width and label show `tailscale ping` latency;
  - rings show live activity: Ollama models on athena, Jellyfin streams on mnemosyne, Transmission downloads on hermes;
  - events (backup snapshot, Ollama answer, playback start, finished download, host or service down/up) pulse into this host and are listed under the map;
  - a server or service down twice in a row sends a notification whose button opens the map on it, and its star collapses;
  - *Ask athena* sends a host's state to the local model;
  - the bar's fleet count becomes a miniature constellation.
- **desktop**: productivity dashboard on `Super + K` and in the bar: a Pomodoro timer with focus time per day (`Super + Shift + K` starts or pauses it, the bar shows the countdown), tasks kept on the machine with optional reminders (`@18:30`), and quick access to the apps launched most from `Super + D`, recent launches weighing more.
- **desktop**: screenshot and recording studio on `Print` (`quickshell/Studio.qml`): region, window or screen; screenshot or record (wf-recorder, optional mic); then annotate (satty), upload to mnemosyne for a link, or delete. `Super + Shift + S`, `Super + Delete` and the new `Super + Shift + R` go through it.
- **desktop**: sticky notes on the wallpaper (`Super + J`, `quickshell/Notes.qml`), frosted like the clock, Markdown, movable and resizable.
- **desktop**: a click on empty sky in the constellation deselects the host.
- **desktop**: the bar restarts on every theme change instead of reloading, so app icons in the launcher no longer go generic after a theme switch, even when the icon theme stays the same.
- **desktop**: login screen in Quickshell (`quickshellGreeterEnable`, on for janus; `common/greeter.nix`, `nixOS/greeter/shell.qml`): greetd runs it in cage, it matches the lock screen and starts Hyprland through uwsm like SDDM did. The session keeps its wallpaper and colours in `/var/lib/qs-greeter` (`hypr/scripts/greeter-sync.sh`).
- **desktop**: focus mode: during a Pomodoro focus, notifications are held back (the timer, reminders and critical ones still show), a card at the break says what came in, and the wallpaper clock shows the countdown.
- **desktop**: *Services* in a server's details in the constellation lists its systemd services to restart one or read its logs (`scripts/fleet-units.sh`).
- **nixos**: `metricsEnable` also lets the main user start and restart services (polkit) and read the journal without sudo.
- **desktop**: colour picker on `Super + Shift + C` (`quickshell/Colors.qml`, hyprpicker, new in the desktop packages) and emoji in the search (`:` then a name).
- **desktop**: window switcher on `Alt + Tab` (`quickshell/Switcher.qml`), most recently used first, with live thumbnails.
- **desktop**: the backup heartbeat under the bar is gone; the bar is 7 px shorter.
- **desktop**: Ask athena (`Super + I`) keeps the conversation when hidden: Esc hides it, the answer keeps coming, and reopening shows the last question and answer; `Ctrl + N` starts over.
- **desktop**: the constellation's host details list CPU, memory and disks in a column.
- **desktop**: the network module opens a WiFi card: the current connection's details, captive-portal warning, and the networks around with join, password and forget.
- **desktop**: the Bluetooth module opens device cards with batteries, one-click connect, and scan-and-pair.
- **desktop**: the battery module opens a 24 h charge and power chart, battery health and the busiest apps.
- **desktop**: CPU, memory, disk, temperature and uptime per host in the constellation, with an alert when a disk passes 90%.
- **desktop**: the constellation lights athena up for a prompt that loads its model, not only for one to a model already loaded.
- **nixos**: `metricsEnable` (`common/metrics.nix`): node-exporter on :9100, tailnet only; on for mnemosyne, athena and hermes.
- **nixos**: `shareEnable` (`common/share.nix`): a read-only file share on :8788 (static-web-server, no listing), tailnet only; on for mnemosyne, in `/data/share`.
- **desktop**: search on `Super + R` (`quickshell/Search.qml`): apps, maths, unit and currency conversion (qalc, new in the desktop packages, set to answer in one unit by `dotfiles/qalculate/qalc.cfg`), tailnet hosts, files, the Jellyfin library and Ask athena in one box.
- **desktop**: clipboard panel on `Super + V` (`quickshell/Clipboard.qml`) instead of the text menu: image previews, search, and pinned snippets that outlive the history.
- **desktop**: the volume popup becomes a mixer: output and input device switchers and a slider per app.
- **desktop**: btop follows the theme switcher (`btop/themes/palette.theme.tmpl`, reloaded with SIGUSR2).
- **desktop**: more Quickshell widgets:
  - **workspace overview** on `Super + Tab`: live miniatures of every workspace on the screen. Click one to go there or a window to focus it, drag a window onto another workspace (or the empty one at the end) to move it, type to find a window and Enter to focus it.
  - **notification center** replaces mako: themed popups with a countdown that pauses on hover, action buttons, an animated card for Twitch alerts, and a drawer from the bar's bell with the history grouped by app, do not disturb (right-click the bell) and clear. While live, only Twitch and OBS pop up; the rest wait in the drawer.
  - **lock screen** replaces hyprlock (`quickshell/Lock.qml`): blurred wallpaper, big clock, weather, now playing with controls, a password pill checked by PAM (hyprlock's service). `lock.sh` falls back to hyprlock when the bar isn't running; `misc.allow_session_lock_restore` lets a restarted bar or hyprlock take the lock back after a crash.
  - **desktop weather**: rain, snow, sleet, fog and storm flashes drawn over the wallpaper from wttr.in's current conditions (`weather.sh` gains `sky`); `qs ipc call sky force <kind>` previews one.
  - **Jellyfin shelf**: a film button in the bar's centre pill shows Continue watching and Recently added posters; one opens its page in Jellyfin. Needs `~/.config/quickshell/jellyfin.json` (see `doc/hyprland-keybinds.md`).
  - **hype meter**: while live, chat, follows, subs, bits and raids fill a bar under the stream pill; it decays over time, and a full bar bursts into sparks on screen.
- **desktop**: the SSH menu (`Super + S`) hides tailnet machines offline for over a week, as the constellation does, so retired hosts drop out.
- **backup heartbeat**: draws the whole past week from the start, using backup-health's new `recentSnapshots` (needs backup-health 0b0d776 or later).
- **homepage**: an *OBS* tile, in a new janus group, links the overlay project's stream control panel through janus's `tailscale serve` (`homepageObsUrl` in mnemosyne's vars); its dot is green while the obs-stream service serves it. It also shows up in `Super + H`.
- **desktop**: every Rosé Pine flavour in the theme switcher: Main (as before), Moon and Dawn (light), each with its GTK theme, Doom theme and herdr app theme.
- **desktop**: Catppuccin Latte, a light theme, in the theme switcher. Themes now also set the GTK/KDE icon themes and the light/dark preference that libadwaita apps follow, and Catppuccin's Doom flavour.
- **desktop**: Quickshell app launcher (`Super + D`, in `quickshell/Menu.qml`): installed apps with their icons, searched by name, description or keyword, best matches first. rofi stays as the fallback when the bar isn't running.
- **desktop**: Quickshell power menu (`Super + Escape` or the bar's power button, `quickshell/Power.qml`), after the quickshell-examples wlogout: lock, sign out, suspend, hibernate, restart, shut down, each with a key, plus the uptime.
- **desktop**: Quickshell OSD (`quickshell/Osd.qml`) replaces swayosd for volume, mute, mic mute and brightness: a themed pill with a level bar on the focused screen. It follows PipeWire, so any volume change shows it; brightness keys go through `quickshell/scripts/osd.sh`. Volume keys use `wpctl` (capped at 100%).
- **desktop**: every `rofi -dmenu` picker (clipboard, WiFi, SSH, services, OBS scenes and stream confirmation, screen timeout and position, opacity, wallpaper, theme, shortcuts) now opens in the Quickshell bar's own menu (`quickshell/Menu.qml`): themed, animated, wallpapers as a thumbnail grid, and the same menu again closes it. `quickshell/scripts/qmenu.sh` takes rofi's options and falls back to rofi when the bar isn't running. The OBS privacy cover also covers these menus.
- **desktop**: Quickshell bar (`dotfiles/quickshell/`) replaces waybar. Same three pills and the same OBS stream pill, plus a sliding workspace highlight, a CPU history graph, a calendar popup, a volume popup with speaker and mic sliders, native tray menus and tooltips everywhere. It reads Hyprland, NetworkManager, BlueZ, PipeWire and UPower directly, follows the theme switcher, and watches the OBS daemon's JSON files instead of waiting for a signal, restarting the daemon if it dies (log in `$XDG_RUNTIME_DIR/obs-stream/daemon.log`). `hypr/scripts/bar.sh` starts it; `Super + Shift + W` hides/shows it.
- **desktop**: theme switcher. `Super + T` picks Catppuccin Mocha, Rosé Pine or Tokyo Night and applies it to the bar, Dolphin and other Qt/KDE apps, GTK apps, rofi, kitty, mako, hyprlock, swaylock, Doom Emacs and herdr (terminal UI and app) at once (`hypr/scripts/theme-menu.sh`, `theme-apply.sh`). Palettes are `dotfiles/hypr/themes/*.theme`; colour configs became `*.tmpl` templates that `post-install.sh` renders with the saved theme. Doom gains `doom-themes` and a Rosé Pine theme of its own.
- **desktop**: a `?` button left of the bar's clock opens a list of every Hyprland shortcut, read live from `hypr/keybinds.lua` (`hypr/scripts/keybinds-menu.sh`).
- **desktop**: `hypr/scripts/obs-stream.mjs`, a streaming daemon started by Hyprland: bar stream pill (live status, viewers, mic), privacy cover over the OBS screen capture while a private window has focus, mako `stream` mode that hides non-Twitch notifications while live, Twitch notifications, OBS pause scene with muted mic while locked, audio levels and end-of-stream recap for the overlay. It also posts a thank-you message in Twitch chat for follows (grouped), subs, resubs, gifted subs, bits and raids (templates in the overlay's `config.js`); bits are also notified and counted in the recap. `Super + M` mutes the mic.
- **desktop**: `Super + Shift + G` opens the OBS control dashboard of the overlay project in a new browser window.
- **desktop**: `Super + G` opens a menu of OBS scenes and switches the live scene through obs-websocket (`hypr/scripts/obs-scene-menu.sh`).
- **desktop**: `Super + Shift + L` opens a rofi menu to pick how long the screen stays on when idle (1–30 min); it edits `hypridle.conf` and restarts hypridle.
- **desktop**: `Super + P` opens a rofi menu to put the external screen left, right, above or below the laptop (`hypr/scripts/screen-position-menu.sh`). The choice is saved in `~/.local/state/hypr/external-position` and read by `monitors.lua`; the bar is restarted so it follows the screen.
- **desktop**: NVIDIA Dynamic Boost (`nvidia-powerd`) on hybrid laptops (`nvidiaPrime`), so janus's GPU can take power from the CPU under load.
- **desktop**: power profiles (performance, balanced, power saver) through power-profiles-daemon, with a bar button that cycles them.
- **herdr**: the herdr desktop app uses a Catppuccin Mocha theme (`dotfiles/herdr-app/themes/catppuccin-mocha.json`). On `herdrEnable` hosts `post-install.sh` copies it to `~/.config/herdr-app` and sets `theme` in the app's `settings.json`.
- **desktop**: Solaar for Logitech devices (MX Master buttons, gestures, battery), started hidden in the tray at login.
- **desktop**: tev, an HDR image viewer, opens `.exr` files.
- **hosts**: janus's SSH key is in `sshAuthorizedKeys`, so herdr on janus can add any host with `hc machine add`.

### Fixed

- **mnemosyne**: SFTP uploads couldn't create folders at the top of `/upload`: a tmpfiles rule set the chroot's `upload/` mount point to `root:root 0755`, and since it's the media drive bind-mounted, that overrode `mediaDir`'s `jellyfin:media 0775`.
- **desktop**: a service that went down stayed green on the fleet map for up to a minute: the service list now refreshes every 10 s while the map is open, like the hosts and metrics.
- **desktop**: over a lossy link (Wi-Fi, away from home) the fleet map showed random reachable services (Forgejo…) as down: a Homepage check that got no answer in time counted as down. `scripts/fleet-status.sh` now retries it once.
- **desktop**: Spotify icons no longer vanish on light themes. Spicetify left some of Spotify's dark-theme greys and whites unmapped, so `spotify.css.tmpl` now maps them to the palette.
- **desktop**: the screenshot region and window pickers (`Super+Shift+S`, the studio) were invisible on light themes, so a press looked like it did nothing. slurp now dims the screen and draws a white border.
- **desktop**: after closing the lid, the lock screen showed on resume but ignored the keyboard, so the only way out was a reboot. The laptop suspended before the lock screen had finished starting; hypridle now holds the suspend until the session is locked (`inhibit_sleep = 3`).
- **desktop**: light themes (Latte, Dawn) no longer turn half dark after a reboot. home-manager, which activates at every boot, was resetting the GTK dark preference, libadwaita's `color-scheme` and the icon theme to dark ones; it no longer sets them, so `theme-apply.sh` owns them.
- **desktop**: a tray item whose icon isn't in the icon theme (wayscriber's) showed an empty slot in the bar. It now shows the app's initial instead.
- **desktop**: every app in the launcher (`Super + D`), the overview and quick access lost its icon after switching between a light and a dark theme: the running bar can't follow an icon theme change (breeze ↔ breeze-dark). `theme-apply.sh` now restarts the bar when the icon theme changes, and reloads it otherwise.
- **janus**: `nvidiaPrime` still held placeholder bus IDs for an Intel iGPU. It now names the real AMD iGPU (`amdgpuBusId = "PCI:194:0:0"`) and the RTX 5070 (`PCI:193:0:0`).
- **desktop**: OrcaSlicer's first-run setup wizard was a blank gray window on NVIDIA hosts. With `nvidiaEnable`, `orca-slicer` in `extraPackages` is now wrapped with `WEBKIT_DISABLE_DMABUF_RENDERER=1`.
- **desktop**: on janus, `monitors.lua` now targets its real outputs: `eDP-2`, and the external screen on any USB-C port (`DP-1`–`DP-4`, each port gives it a different name). Before, its screen and workspace rules didn't apply there.
- **desktop**: OBS couldn't use NVENC on NVIDIA hosts ("Cannot load libnvidia-encode.so.1"): its wrapper left the driver dir out of `LD_LIBRARY_PATH`. `nvidiaEnable` hosts now get OBS built with `cudaSupport`.
- **desktop**: Blender's Cycles rendered on the CPU even with a GPU selected ("Neither precompiled kernels nor CUDA compiler was found, unable to use CUDA"): the nixpkgs build ships no CUDA kernels. `nvidiaEnable` hosts now get Blender built with `cudaSupport`.
- **mnemosyne**: Jellyfin crash-looped because the 24 GB root disk was full (it won't start with under 2 GiB free). Its data and cache now live in `jellyfinDataDir` (new var, default `/var/lib/jellyfin`; mnemosyne uses `/data/media/jellyfin`). The export/restore scripts read the path from the unit. `/var/lib/jellyfin` becomes a link to it, because Jellyfin's database keeps the old absolute paths (without it, images went missing and libraries hung while loading).
- **nix**: Nix now collects garbage during builds when free space drops below 2 GiB (`min-free`/`max-free`), instead of only on the weekly timer, and the journal is capped at 300 MB.
- **desktop**: double-clicking a file in Dolphin did nothing and "Open with" was empty: outside Plasma there was no `applications.menu` for KDE to list apps from. `home-desktop.nix` now provides one.
- **desktop**: the external screen started at x=1536, inside janus's 2048-wide laptop screen. Its position now follows the laptop's width and scale.

### Changed

- **desktop**: `Super + Enter` opens kitty instead of `Super + T`, which is now free.
- **desktop**: the external screen now sits to the left of the laptop by default instead of the right.
- **janus**: the Zed editor and BeeRef via `extraPackages`.
- **mnemosyne** (breaking): Immich's storage moves back to `/data/media/immich` and `/data/media/Photo` returns to Jellyfin (`0775 jellyfin:media`). Add `Photo` in Immich as an External Library (see `doc/hosts.md`). Stop `immich-server` and move its six storage folders back before deploying.
- **janus**: laptop screen scale 1.25 → 1.6 (bigger text and UI); other hosts keep 1.25.
- **janus**: the Modrinth App comes from Flathub through the new optional `flatpakApps` key (`common/flatpak.nix`), instead of `extraPackages`, whose source build kept timing out on npm downloads.

### Removed

- **desktop**: the homelab services menu's shortcut (`Super+H`, now the shortcut list); `hypr/scripts/services-menu.sh` still runs by hand.
- **desktop**: mako and its theme template; the bar's notification center does its job, including stream mode. `post-install.sh` deletes `~/.config/mako` and `~/.config/swaylock`.
- **proteus** host (WSL laptop) and its n8n SSH check. `usbipAutoAttach` stays for any WSL host.
- **janus-vm** host, with what only it needed: swaylock and its themed config (`lock.sh` always uses hyprlock), the VirtualBox branch of `wallpaper.sh` (swaybg stays as hyprpaper's fallback), its monitor rule and its n8n SSH check.
- **desktop**: wlogout, replaced by the Quickshell power menu.
- **desktop**: swayosd, replaced by the Quickshell OSD.
- **desktop**: waybar and gsimplecal, replaced by the Quickshell bar and its calendar. Its weather and fleet scripts moved to `dotfiles/quickshell/scripts/`; `post-install.sh` deletes the old `~/.config/waybar` and `~/.config/gsimplecal`. The OBS daemon no longer signals waybar.

## [0.25.2] — 2026-11-28

### Removed
- Desktop hosts: nm-applet's tray icon, a second network indicator next to
  waybar's network module. `nm-connection-editor` is still installed.

## [Unreleased]

### Added
- obs-stream serves `/now-playing` on 127.0.0.1:4456: the current `playerctl` track for the overlay's « en écoute » widget

## [0.27.0] - 2026-11-28

### Added
- vaultGardenerYtdlpUrl: where vault-gardener finds the yt-dlp-API to clip YouTube links (athena: http://hermes:3003); the docs note its usage log, read by the AI usage dashboard

## [0.26.1] - 2026-11-28

### Changed
- vault-gardener's docs, descriptions and unit name now say what it runs today: the Telegram bot and its web page on :3010, sharing the same state; the Settings overrides file and the restart after updating are documented; doc/overview.md lists it on athena
- n8n's optional public-webhook comment uses a neutral example instead of the old gardener's Telegram Trigger

### Removed
- The doc paragraph about the previous gardener (its n8n workflow, Hermes profiles and one-time cleanup steps)

## [0.26.0] - 2026-11-28

### Added
- Homepage on mnemosyne: a Vault gardener tile in athena's group, linking to its web page (:3010), with a widget showing what's waiting, the next run, notes to fix and the model's state (from vault-gardener's /api/summary, v0.10.0)

## [0.25.1] - 2026-11-27

### Fixed
- vault-gardener couldn't push accepted changes on athena ("could not read Username"): the unit's git credentials setting was split at its space by systemd, so git looked for ~/.git-credentials instead of ~/.config/vault-gardener/git-credentials; the value is now quoted

## [0.25.0] - 2026-11-27

### Added
- athena runs vault-gardener (vaultGardenerEnable, common/vault-gardener.nix): its Telegram bot as a service and its weekly run on a timer (Monday 07:00, vaultGardenerSchedule), from the repo install.sh clones into /data/projects; settings in /etc/vault-gardener/config.toml, secrets in ~/.config/vault-gardener

### Removed
- The previous vault-gardener's pieces on athena: n8nPublicUrl (no more Tailscale Funnel for n8n's webhooks), the man-page and vault-search repos in projectRepos, and common/hermes-tools.nix with the hermes-man-page image

## [0.24.0] — 2026-11-26

### Changed
- Desktop hosts: the wifi and Bluetooth icons are gone from the waybar tray, since the network and bluetooth modules already show them. `nm-applet` no longer runs (`programs.nm-applet` is off; `nm-connection-editor` stays). `blueman-applet` still runs as the pairing agent, with its StatusNotifierItem plugin disabled.

## [0.23.1] — 2026-11-26

### Fixed
- hypridle: the screen no longer goes black right after waking from suspend (lid close/open). The DPMS calls passed a bare string to `hl.dsp.dpms`, which Hyprland's Lua API ignores and treats as a toggle, so "screen on" after sleep turned the screen off. They now pass `{ action = "on" | "off" }`.

## [0.23.0] — 2026-11-26

### Added
- athena: Ollama also pulls `qwen3:14b` (~9 GiB) alongside `qwen3.5:9b`.

## [0.22.0] — 2026-11-26

### Changed
- **Breaking:** mnemosyne: Immich's library moved from `/data/media/immich`
  to `/data/media/Photo`, which Immich now owns (Jellyfin and SFTP can no
  longer use it). Move existing files over before deploying (see
  `doc/hosts.md`).

## [0.21.1] — 2026-11-25

### Changed
- Host vars: removed a stray blank line before `immichEnable`.

## [0.21.0] — 2026-11-25

### Added
- mnemosyne: Immich 3 photo and video library on `:2283` (`immichEnable`),
  tailnet-only, with its library on the media drive so the daily backup
  covers it. Homepage has an Immich tile. Immich and its NixOS module come
  from a new `nixpkgs-unstable` input, since 26.05's Immich 2.x is end-of-life
  and marked insecure.

## [0.20.0] — 2026-11-25

### Added
- Hyprland: screen layout in `hypr/monitors.lua`. The laptop stays on the left
  and the HDMI screen on its right, even after reconnecting. Workspaces 1–5
  belong to the laptop and 6–10 to the external screen, and they move back
  when it returns, along with the wallpaper.

## [0.19.0] — 2026-11-25

### Added
- n8n: optional `n8nPublicUrl` (athena: `https://athena.tailf126c6.ts.net/`).
  It sets n8n's `WEBHOOK_URL` and opens a Tailscale Funnel for the `/webhook`
  and `/webhook-test` paths only, so services like Telegram can reach n8n
  triggers; the editor stays tailnet-only. Needs the `funnel` node attribute
  for the host in the tailnet policy. Undo with `tailscale funnel reset`.

## [0.18.1] — 2026-11-25

### Fixed
- Desktop hosts: hypridle ran twice (the hyprlock module's user service and
  hyprland.lua's), so the laptop screen could stay dimmed to black and a
  monitor could stay off after idle. Only hyprland.lua's copy runs now.

## [0.18.0] — 2026-11-25

### Added
- echo and janus: OrcaSlicer, the 3D-printer slicer.

## [0.17.0] — 2026-11-24

### Added
- athena: clones the man-page and vault-search MCP servers for Hermes Agent's
  writer profile, and builds the `hermes-man-page` sandbox image
  (`common/hermes-tools.nix`, `hermesAgentEnable`) only when it's missing or
  its Dockerfile/lookup.sh changed. The writer profile setup is in
  `doc/hosts.md`.

## [0.16.3] — 2026-11-24

### Changed
- Every host: Git remembers HTTP logins (Forgejo on mnemosyne) after the
  first push, in `~/.git-credentials`. Use a Forgejo access token as the
  password.

## [0.16.2] — 2026-11-24

### Fixed
- Hyprland: Oxygen Not Included opens fullscreen on the laptop screen. On the
  external screen, or tiled, its mouse clicks didn't register.

## [0.16.1] — 2026-11-24

### Fixed
- Desktop hosts: Bluetooth headphones (Rêve gris) played no sound over AAC.
  WirePlumber no longer offers AAC, so they connect with SBC.

## [0.16.0] — 2026-11-24

### Added
- echo: Steam with Proton and GE-Proton, plus GameMode (`gamingEnable`).

## [0.15.1] — 2026-11-24

### Fixed
- Waybar: no longer crashes when a wireless mouse's receiver is unplugged. The
  battery module only reads the laptop battery instead of every power supply.

## [0.15.0] — 2026-11-24

### Changed
- Hyprland: the Super+W wallpaper menu shows a grid of thumbnails. They're
  cached in `~/.cache/wallpaper-menu`, so only new images slow down opening.

## [0.14.1] — 2026-11-24

### Fixed
- Hyprland: Obsidian is translucent like the other apps. The rule matched
  `obsidian`, but its window class is `md.obsidian.Obsidian`.

## [0.14.0] — 2026-11-24

### Added
- Hyprland: Super+W opens a rofi menu of the images in `~/Pictures/Wallpapers`
  and switches the wallpaper. The choice is kept for the next login. It
  replaces the quickshell picker, which wasn't installed.

## [0.13.7] — 2026-11-22

### Changed
- SearXNG: back to Bing only. Google returns no results from athena and
  DuckDuckGo, Startpage and Brave block it; Qwant, Yahoo and Mojeek fail too.

## [0.13.6] — 2026-11-22

### Changed
- SearXNG: Google, DuckDuckGo, Startpage and Brave are enabled again next to
  Bing. From athena they may still return nothing or CAPTCHAs.

## [0.13.5] — 2026-11-22

### Fixed
- Hyprland: the SSH (Super+S), services (Super+H), Wi-Fi (Super+N) and
  opacity (Super+O) menus did nothing when opened from their shortcut. Their
  scripts pointed at `/bin/bash`, which NixOS doesn't have.

## [0.13.4] — 2026-11-22

### Changed
- Hyprland: Firefox windows are no longer transparent.

## [0.13.3] — 2026-11-22

### Changed
- Waybar: the network and Bluetooth modules show only their icon (plus
  headphone battery), not the Wi-Fi or device name. Names stay in the
  tooltips. These and the volume and battery modules have tighter padding,
  and a single space between icon and percentage.

### Removed
- Waybar: the now-playing media module.

## [0.13.2] — 2026-11-22

### Fixed
- Desktop hosts: Bluetooth headphones that can also send audio (e.g. Rêve
  gris) connected as an input with no sound output. WirePlumber no longer
  takes the receiving roles, so phones can't stream audio to the desktop.

## [0.13.1] — 2026-11-22

### Fixed
- Hyprland: region screenshot moved from `Delete` to `Print` and
  `Super + Shift + S`, so the Delete key works in apps again.

## [0.13.0] — 2026-11-22

### Added
- Hyprland: 4-finger horizontal touchpad swipe switches workspace.

### Fixed
- `scripts/install.sh` is executable again.

## [0.12.1] — 2026-11-21

### Changed
- The main user is in `dialout` on every host, not only on WSL hosts with
  `usbipAutoAttach`, so USB serial boards open without sudo. Log out and
  back in after the rebuild.

## [0.12.0] — 2026-11-21

### Added
- **echo** host: second Hyprland desktop client (real machine, no NVIDIA
  or Steam, herdr app). Its `hardware-configuration.nix` is a placeholder.
- janus: Modrinth App (Minecraft launcher) and Godot via `extraPackages`.
- echo: Godot via `extraPackages`.
- n8n: `n8n/workflows/host-health.json`, a workflow that checks SSH and
  every service on all hosts every 15 minutes and POSTs to a webhook when
  the set of failing checks changes.
- **Forgejo Actions CI** on mnemosyne: `forgejoRunnerEnable` toggle
  (`common/forgejo-runner.nix`) runs a `forgejo-runner` with the
  `native:host` label, so jobs use the host's Nix. Its registration token
  is created on first deploy by the `forgejo-runner-token` service
  (`forgejo-cli actions generate-runner-token`) and kept outside the repo
  and the Nix store. Forgejo's Actions are enabled explicitly.
  A second `docker` label (`node:20-bookworm`, host networking) runs
  container jobs for other repos such as bacon-buddy.
- treefmt lints: deadnix (lambda arguments kept) and statix, alongside
  alejandra.

- WSL: optional `usbipAutoAttach` var attaches USB devices from Windows
  through usbipd and adds the user to `dialout`. proteus attaches its
  T-Beam Supreme (`2-1`).

### Changed
- **Breaking:** CI moved from `.github/workflows` to
  `.forgejo/workflows/ci.yml`; it no longer installs Nix per job. It needs
  mnemosyne rebuilt with the runner.
- Every `.nix` file formatted by `nix fmt` (layout only, plus statix
  rewrites such as `inherit (vars) initialPassword`). Host derivations are
  unchanged.

### Fixed
- The formatting check failed on every file, since nothing had been
  formatted. `hardware-configuration.nix` files are now excluded from
  treefmt, as they're machine-generated.

## [0.11.0] — 2026-11-16

### Added
- n8n: optional `n8nCommunityNodes` var installs pinned community node
  packages into the custom image and loads them through
  `N8N_CUSTOM_EXTENSIONS`. athena gets `n8n-nodes-forgejo@0.2.0` (Forgejo
  node and credential).

### Fixed
- mnemosyne: yt-dlp-API on hermes can push over SFTP; its key
  (`yt-dlp-api@hermes`) is now in `sftpPublicKeys`.

## [0.10.0] — 2026-11-16

### Added
- **Hermes Agent** (Nous Research) on athena: new `hermesAgentEnable` toggle
  (default `false`). `scripts/post-install.sh` runs its upstream installer
  non-interactively, without Chromium or the computer-use driver; nix-ld is
  turned on for it. Configured once with `hermes setup` against Ollama.
- `CHANGELOG.md` and version tags for the whole history.

### Changed
- athena: Ollama context raised from 32K to 64K (`OLLAMA_CONTEXT_LENGTH`),
  the minimum Hermes Agent accepts. `qwen3.5:9b` still fits fully on the GPU.

### Fixed
- Upstream installers (Hermes Agent) failed when appending a PATH line to
  home-manager's read-only `.bashrc`, `.profile` and `.bash_profile`. All
  three now contain the guarded `~/.local/bin` PATH line those installers
  look for. `post-install.sh` checks Hermes's own completion marker, so an
  interrupted install is retried.

## [0.9.0] — 2026-11-15

### Added
- athena (AMD BC-250) local AI:
  - `aiBackend` var picks `pkgs.ollama-<backend>`; athena uses `vulkan`
    (ROCm doesn't support gfx1013), with `OLLAMA_IGPU_ENABLE=1` because
    Ollama otherwise skips the BC-250 as an integrated GPU.
  - Model `qwen3.5:9b` (was `qwen2.5:0.5b`), single loaded model, q8_0 KV
    cache, flash attention, via the new `aiEnvironment` var.
  - `kernelParams` var; athena raises `ttm.pages_limit` so the GPU can use
    all 16 GiB.
  - `swapfileGB` var; athena gets 16 GiB so Open WebUI's local build isn't
    OOM-killed.
  - [bc250-nixos](https://github.com/TesseractCat/bc250-nixos) flake input
    behind `bc250Enable`: CPU core unlock (6c/12t to 8c/16t), GPU governor,
    nct6687 sensors, zswap.
  - `extraPackages` var (nixpkgs attribute names); athena gets `amdgpu_top`,
    `pciutils` and `lm_sensors`.
- **SearXNG** on `:8888` for every `aiEnable` host, wired into Open WebUI's
  web search and usable from n8n agents. Secret key generated on first boot.
- **n8n**: optional locally built image with npm packages for the Code node
  (`n8nNpmPackages`) and a Catppuccin Mocha dark theme (`n8nCatppuccin`).
- **Open WebUI**: optional Catppuccin Mocha dark theme
  (`openWebuiCatppuccin`), written as `custom.css` after each start.
- [openwebui-usage](http://mnemosyne:3000/enexolgort/openwebui-usage)
  token-usage dashboard on athena (`:3007`) and its *AI usage* Homepage tile.
- Herdr homelab-services plugin (`dotfiles/herdr/plugins`).

### Changed
- SearXNG uses Bing only (plus Wikipedia/Wikidata): from athena, Google
  returns nothing, DuckDuckGo/Startpage answer with CAPTCHAs and Brave
  rate-limits. No default language, since Bing returns unrelated results
  with one set.
- Docs: `projectRepos` examples point at Forgejo; `projectsDir` is read only
  from `defaults.nix`.

### Fixed
- Shell scripts are tracked as executable again.

## [0.8.0] — 2026-11-14

### Added
- Forgejo themed Catppuccin Mocha (mauve); the CSS is copied as root rather
  than linked through tmpfiles.

### Changed
- Claude Code is on every host by default (`claudeEnable = true` in
  `defaults.nix`); enabled on hermes and athena first.
- Non-login bash shells (herdr panes, terminal tabs) load home-manager's
  session variables.

### Fixed
- nixpkgs renames: `services.ollama.acceleration` removed (now the
  `ollama-cpu` package) and deprecated `xorg.*` package names.

## [0.7.0] — 2026-11-12

### Added
- **proteus** host (WSL, second main laptop).
- janus: NVIDIA driver (`nvidiaEnable`) and Steam (`gamingEnable`);
  FileZilla on desktop hosts.
- **herdr**: `herdrEnable` toggle installs the desktop app with its upstream
  installer; herdr-core is installed on every host. Tracked herdr config in
  Catppuccin Mocha, semi-transparent like kitty.
- `claudeEnable` toggle; Claude Code installed with its native installer
  (not nixpkgs), with nix-ld.
- The Windows SSH key is authorized for the main user on every host.
- GitHub CLI on every host; python3 in `home.nix` for herdr's Claude Code
  hook.
- **Dockhand** Docker UI on mnemosyne (`:3006`).

### Changed
- SSH and Samba are tailnet-only.
- `post-install.sh` keeps going when the Doom install or sync fails.

### Fixed
- Service tests: yt-dlp-API on hermes, transmission-API on `:3002`, right
  repos cloned per host, every service covered.
- Duplicate btop and Doom install removed.

## [0.6.0] — 2026-11-09

### Added
- **git-dashboard** cloned and run on mnemosyne, with a Homepage tile.
- Backup health on Homepage and in waybar.
- waybar: fleet-status module (from the Homepage API) and wttr.in weather.
- Hyprland: rofi menus for SSH and homelab services.
- `CLAUDE.md`; comments trimmed repo-wide.

### Changed
- **Breaking:** Forgejo moved from hermes to mnemosyne, data on the
  backed-up media HDD; local Docker containers can reach it on `:3000`.
- Homepage tiles show each service's port.
- `install.sh` builds Compose projects on first clone.

### Removed
- **Breaking:** argus host and the monitoring hub.

### Fixed
- wlogout falls back to Hyprland exit when `uwsm stop` is refused.
- mnemosyne: transmission-webUi repo name in `projectRepos`.

## [0.5.0] — 2026-11-07

### Added
- **janus-vm** host: VirtualBox copy of janus (software GL, CPU lock screen
  and wallpaper).
- `ytdlpEnable` (yt-dlp CLI on hermes); yt-dlp-webUi cloned on mnemosyne;
  Homepage tiles for yt-dlp-API and the Video UI.
- Catppuccin Mocha desktop: hyprlock, waybar, kitty, rofi, Qt/KDE apps
  (Dolphin), GTK, SDDM, wlogout, mako; Posy's cursor; wallpaper images.
- Desktop essentials: dialogs, USB, OSD, default apps; square-tile power
  menu with uptime; waybar calendar popup; Bluetooth button.
- Apps on desktop hosts: Claude Code (replacing VS Code), Hoppscotch,
  Blender, Discord, OBS Studio.

### Changed
- `install.sh` pulls already-cloned project repos and rebuilds their Docker
  images; a real `hardware-configuration.nix` in the repo wins.
- Hyprland: AZERTY workspace keys, arrow keys for focus/move/resize, lock on
  Super+L, new windows not maximized, waybar space reserved.
- `post-install.sh` refuses to run as root.

### Fixed
- Hyprland 0.55 Lua-config breakages (monitor scale, `hyprctl dispatch`);
  uwsm enabled so the SDDM session starts.
- Wallpaper falls back to swaybg when hyprpaper fails.
- Bluetooth button notifies instead of erroring without an adapter.

## [0.4.0] — 2026-11-04

### Added
- **janus** desktop host (Hyprland).
- **Homepage** fleet dashboard (`:8082`) on mnemosyne.
- n8n on athena; yt-dlp-API cloned on hermes.

### Changed
- **Breaking:** NixOS upgraded to 26.05.

### Fixed
- sftp: `fsType = "none"` on the media bind mount, required since 26.05.

## [0.3.0] — 2026-10-23

### Changed
- **Breaking:** hosts renamed: dusty → **mnemosyne**, headless →
  **hermes**, shadow → argus; new **athena** host. headfull dropped.
- hermes: Forgejo replaces Obsidian/CouchDB.
- mnemosyne uses systemd-boot; `install.sh` skips hardware configs of
  removed hosts.

### Removed
- scrapy host; Forgejo removed from headless.

### Fixed
- dusty backup drive UUID.

## [0.2.1] — 2026-09-08

### Changed
- n8n disabled on headless.

### Notes
- A `vps` host (Ollama + Open WebUI, GRUB on `/dev/sda`, pinned to
  nixos-26.05) and `fix-vps-hardware-config.sh` were added and removed the
  same day; nothing of it remains.

## [0.2.0] — 2026-08-14

### Added
- `install.sh --regen-hardware`.
- nm-applet for graphical network management.
- `.gitattributes` enforcing LF line endings.
- Own tracked Hyprland config under `dotfiles/hypr`, same pattern as Doom
  (after trying the 43PR/dotfiles integration).
- dusty: real `hardware-configuration.nix` and drive UUIDs.

### Changed
- Bootloader is per host: GRUB for headfull (legacy BIOS VM), systemd-boot
  for dusty and shadow.
- Desktop app setup moved from `home.activation` to `post-install.sh`;
  neofetch skipped in the dotfiles copy loop.
- Docs: GNOME and gui-start/gui-stop dropped; personal-project disclaimer.

### Removed
- GNOME and GDM; SDDM + Hyprland is the only desktop stack.

### Fixed
- `nix eval --raw` crashed on the boolean `desktopEnable`, silently skipping
  dotfiles deployment.
- PipeWire gap and missing desktop packages.
- Doom install: invalid `--no-fonts` flag removed; source path moved to
  `dotfiles/doom`.

## [0.1.0] — 2026-08-10

First version.

### Added
- NixOS flake that builds one system per directory under `nixOS/hosts/`,
  merging `hosts/defaults.nix` with each host's `vars.nix`.
- Hosts: dusty, shadow, headfull, headless, scrapy.
- One module per service in `nixOS/common/`, each behind a `*Enable` toggle:
  Jellyfin, CouchDB, Forgejo, Ollama + Open WebUI, n8n, SFTP, Docker,
  restic backups, monitoring.
- home-manager config and tracked desktop dotfiles.
- `scripts/`: install, post-install, health checks, Jellyfin export/restore.
- README with the homelab architecture diagram.

### Fixed
- Thunar through `programs.thunar.enable` (its package moved under `xfce`).

---

## Tagging a release

1. Move the "Unreleased" entries under a new `## [x.y.z] — YYYY-MM-DD`
   header.
2. Commit, then tag and push:

```bash
git tag -a v0.12.0 -m "v0.12.0"
git push && git push --tags
```
