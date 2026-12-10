# Configuration — hosts/defaults.nix + per-host vars.nix

Shared values (edit for changes that apply to every machine) live in `nixOS/hosts/defaults.nix`:

```nix
{
  system = "x86_64-linux";
  timeZone = "Europe/Paris";
  locale = "en_US.UTF-8";
  keyMap = "fr";                 # AZERTY. "be" for Belgian AZERTY, "us" for QWERTY

  initialPassword = "changeme";

  mediaDir = "/data/media";
  sftpDir = "/data/sftp";
  projectsDir = "/data/projects";

  sftpPublicKeys = [ "ssh-ed25519 AAAA... your-key" ];

  couchdbAdminUser = "admin";
  couchdbAdminPass = "changeme-couchdb";

  gitAdminUser = "gituser";
  gitAdminPass = "changeme-git";

  sambaWorkgroup = "WORKGROUP";
  extraMounts = [ ];

  backupEnable = false;
  backupRepo = "/mnt/backup/restic-repo";
  backupPassword = "changeme-restic-backup-password";

  secretsEnabled = false;
  notifyWebhook = "";
}
```

Per-machine values (hostname, username, which services run, project repos) live in `nixOS/hosts/<name>/vars.nix` — see [hosts.md](./hosts.md) for the full multi-host reference. Example (`hosts/mnemosyne/vars.nix`):
```nix
{
  hostname = "mnemosyne";
  username = "enexolgort";
  gitEmail = "enexolgort@mnemosyne.local";
  targetType = "real";

  jellyfinEnable = true;
  obsidianEnable = false;
  gitServerEnable = false;
  aiEnable = false;

  projectRepos = [ "http://mnemosyne:3000/enexolgort/transmission-webUi" ];
}
```
The final config for a host is `defaults.nix` merged with that host's own file — the host's values win on any overlap.

## Extra storage drives (real machine hosts only)
For physical drives beyond the boot disk, add them to `extraMounts` — in `hosts/defaults.nix` if every real-machine host should see it, or in a specific host's own `vars.nix` if it's just for that machine:
```nix
extraMounts = [
  {
    device = "/dev/disk/by-uuid/XXXX-XXXX-XXXX-XXXX";
    mountPoint = "/mnt/storage1";
    fsType = "ext4";
    options = [ "defaults" "nofail" ];
  }
];
```
Find the UUID with `sudo blkid` once the drive is physically connected. `nofail` is deliberate and set by default — without it, a missing or disconnected drive would block boot entirely. With it, the system just comes up without that mount if the drive isn't there.

This only applies to `targetType = "real"` hosts — WSL doesn't have physical drives to mount this way.

## Backups, secrets, and monitoring
Three more opt-in features, all off by default in `hosts/defaults.nix`:
- **Backups** (restic) — see [backups.md](./backups.md). Which paths get backed up is automatically conditional on that host's own `jellyfinEnable`/`obsidianEnable`/`gitServerEnable`.
- **Secrets** (sops-nix) — see [secrets.md](./secrets.md)
- **Monitoring** — runs `check-remote.sh` every 15 minutes from each server itself; set `notifyWebhook` to get notified on failure

## Before you deploy — replace these placeholders
| Variable | Where | What to change |
|---|---|---|
| `couchdbAdminPass`, `gitAdminPass` | `hosts/defaults.nix` | real passwords |
| `sftpPublicKeys` | `hosts/defaults.nix` | your actual SSH public key(s) |
| `sshAuthorizedKeys` | `hosts/defaults.nix` | public keys allowed to log in as the main user on every host (needed for key-only tools like herdr's `hc machine add`) |
| `hostname`, `username`, `gitEmail` | each `hosts/<name>/vars.nix` | per machine |

**On secrets:** `initialPassword`, `couchdbAdminPass`, `gitAdminPass` land in plaintext in the Nix store (world-readable) until `secretsEnabled` is turned on — see [secrets.md](./secrets.md).

## Assumptions / design choices made
- **Everything sensitive is locked to your tailnet.** The firewall trusts only the `tailscale0` interface — Jellyfin, CouchDB, Forgejo, Ollama/Open WebUI, and SSH/SFTP are not reachable from your LAN or the internet, only from devices in your Tailscale network. Samba is tailnet-only too, and only on real-machine hosts; not enabled on WSL at all (nmbd crashes on WSL2's NAT networking).
- **Obsidian sync**: Obsidian's own paid Sync service can't be self-hosted. CouchDB + the community plugin **"Self-hosted LiveSync"** is the standard self-hosted alternative, tailnet-only.
- **SFTP**: a separate, unprivileged `sftpuser` account, chrooted to `sftpDir`, bind-mounted to `mediaDir/upload` — can only ever write into the media folder. Key-based auth only.
- **Dockhand (`mnemosyne`)**: Docker management UI, official image on host networking (:3006, since Forgejo holds its default :3000). It mounts the Docker socket, which is root-equivalent, so it stays tailnet-only.
- **Local AI (`athena`)**: Ollama + Open WebUI, both real NixOS modules, CPU-only by default. Plus n8n (official Docker image, port 5678).
- **athena's briefing (n8n)**: a frosted card on the first screen's wallpaper, top left above the clock (`quickshell/Briefing.qml`), under every window like the clock. An n8n workflow on athena gathers the weather, open Forgejo issues and PRs and what Jellyfin added in the last day, and athena's model sums it up in a few lines; rows open the PR or the episode. It's fetched once a day: when the bar starts, if the saved one (`~/.local/state/quickshell/briefing.json`) isn't today's, else at the first 10-minute check after 05:00, so theme changes don't wake the model. A failed fetch keeps the last briefing and retries every 10 minutes. Click the owl to fetch again (or `qs ipc call briefing refresh`), the speaker to hear it read by Piper (never while live). The weather is for `WEATHER_LOCATION`, like the bar's, sent as `?location=`; empty lets wttr.in guess. The workflow lives in n8n, so the repo keeps an export, [`n8n-briefing.json`](./n8n-briefing.json): import it in n8n (*Workflows → Import from File*) and activate it; it works with the weather alone. To add Forgejo and Jellyfin, give each node a *Header Auth* credential (`Authorization: token <Forgejo token>`, `X-Emby-Token: <Jellyfin API key>`), put your Jellyfin user ID in its URL, and enable the nodes. After a change in n8n, export it again over this file. `post-install.sh` downloads the Piper voice (`PIPER_VOICE` picks another).
- **athena's owl**: a little owl perched on the clock's glass pane, first screen (`quickshell/Owl.qml`), drawn in the theme's colours. It reacts to what the shell already knows: puffed up with a red "!" while a fleet host or service is down, head tilting while Ask athena or the briefing waits on the model, beak moving while Piper reads, asleep from midnight to 06:00, fanning itself at 85 °C, reading glasses during a Pomodoro focus. While music plays (any MPRIS player) it puts headphones on and bops to the beat, with notes rising; it runs its own `cava` for the beat only while the desktop shows, nods along quietly during focus, stays awake at night, and names a new track at most every 4 minutes. Its eyes follow the cursor while the desktop shows (`hyprctl cursorpos`, only then), it glances at new notifications, stretches on unlock and at the end of a focus session, and says a line when the fleet changes or a new briefing arrives. Left click pets it (hearts and a quip, or wakes it at night), right click opens Ask athena. While live it only talks when clicked. Ask, the briefing and the lock screen report to it through `quickshell/Athena.qml`.
  - **Outfits**: the weather the bar already fetches (`Sky.qml`, and the temperature from `scripts/weather.sh`) dresses it: an umbrella in the rain, a scarf at 6 °C or less, sunglasses on a warm clear afternoon. The season picks a hat: Santa in December, a witch's hat from 24 October, a party hat at New Year and on your birthday (`OWL_BIRTHDAY=MM-DD` in the bar's environment), else a beanie in the snow.
  - **Flights** (`quickshell/OwlFlight.qml`): when windows cover the wallpaper, the lines that matter (a host or service down or back, a new briefing, a break, heat) don't stay hidden: a copy of the owl flies over the windows on its own layer, hovers near the top with the line, and flies home. Never over a fullscreen window or while live, at most once a minute except alarms; a click sends it home. To see an alarm without breaking anything, `qs ipc call fleet down mnemosyne Jellyfin` fakes a service going down; the next real check, within a minute, brings it back up.
  - **Feeding**: drop a file, a folder, a link or some text on the owl and it chews it up: `scripts/owl-feed.py` turns it into text (text and code, PDFs through `pdftotext` from `poppler-utils`, Word and ODT, web pages; the first 8000 characters) and Ask athena opens to sum it up. Pictures and media files are politely refused.
- **Tailscale SSH**: enabled via a one-time `tailscale up --ssh` command per machine (see [first-boot-setup.md](./first-boot-setup.md)).

[← back to overview](./overview.md)
