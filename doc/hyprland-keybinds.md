# Hyprland keyboard shortcuts

Pulled directly from the [43PR/dotfiles](https://github.com/43PR/dotfiles) `hypr/keybinds.conf`. `Super` is the Windows/Cmd key (`$mod`).

## Launch apps
| Shortcut | Action |
|---|---|
| `Super + Enter` | Open terminal (kitty) |
| `Super + D` | App launcher: search installed apps by name, description or keyword (the bar's menu; rofi if the bar isn't running). `f: words` searches Google in a new floating window of the default browser (`hypr/scripts/web-search.sh`) |
| `Super + E` | File manager (Dolphin) |
| `Super + B` | Browser (Firefox) |
| `Super + C` | Claude Code (in kitty) |

## Controllers
| Shortcut | Action |
|---|---|
| `Super + N` | WiFi picker (menu — `hypr/scripts/wifi-menu.sh`) |
| `Super + Shift + N` | Full network settings (`nm-connection-editor`) |
| `Super + A` | Audio mixer (`pavucontrol`) |
| `Super + Shift + B` | Bluetooth manager (`blueman-manager`) |
| `Super + Shift + L` | Idle time before the screen turns off (menu — `hypr/scripts/screen-timeout-menu.sh`) |
| `Super + P` | Put the external screen left, right, above or below the laptop (menu — `hypr/scripts/screen-position-menu.sh`); the choice is kept in `~/.local/state/hypr/external-position` |

## Homelab
| Shortcut | Action |
|---|---|
| `Super + S` | SSH into a tailnet machine (menu — `hypr/scripts/ssh-menu.sh`, opens in kitty; machines offline for over a week are hidden) |
| `Super + I` | Ask athena's local model (`quickshell/Ask.qml`, Ollama `qwen3.5:9b`): the answer streams into a card over the screen. athena answers as an owl with a dry wit (the `persona` system prompt), and its owl icon reacts: it tilts its head while waiting (with a rotating status where the model name sits), bobs while answering, blinks when idle and shakes on an error; a finished answer shows its token count, speed and time, and one that finishes while the card is hidden plays a chime. Enter asks a follow-up, Ctrl+C copies, Ctrl+N starts over. Esc only hides it: the answer keeps coming, and `Super + I` brings back the last question and answer. Hidden from the stream by the privacy cover. `qs ipc call ask question "…"` asks from a script |
| `Super + Shift + I` | Same, with the selected text sent along as context |

## Streaming
| Shortcut | Action |
|---|---|
| `Super + G` | Switch the live OBS scene (menu — `hypr/scripts/obs-scene-menu.sh`, via obs-websocket; needs OBS's WebSocket server on) |
| `Super + Shift + G` | Stream cockpit (`quickshell/Cockpit.qml`, `hypr/scripts/stream-cockpit.sh`), since OBS can't dock a browser on Wayland: status and start/stop, mic, bitrate, viewer graph, mic and desktop audio meters, scene buttons, last follower and recent Twitch events, and the chat (read anonymously). Without the bar it opens the overlay's `dashboard.html` in the browser; that dashboard is also the *OBS* tile on mnemosyne's Homepage, through janus's `tailscale serve` (`homepageObsUrl`) |
| `Super + M` | Mute / unmute the mic in OBS (`hypr/scripts/obs-stream.mjs mic`); state shown in the bar |

`hypr/scripts/obs-stream.mjs daemon` (started by `hyprland.lua`) runs alongside OBS:

- **Bar stream pill**, left of the status pill: `● LIVE` with duration and viewers (or `OFF`/`● REC`), then the mic. A red glow breathes around it while live. Click the first to start/stop the stream (asks first), right-click it to switch scenes, click the mic to mute. Hidden while OBS is closed. The daemon writes `$XDG_RUNTIME_DIR/obs-stream/{live,mic}.json`, which the bar watches.
- **Privacy cover**: while a private window has focus (Discord, Obsidian, FileZilla, nm-connection-editor, OBS, Claude Code, `ssh` kitty windows, Firefox private/mail/bank/Twitch-dev tabs) or a menu (or rofi) is open, OBS shows the `Néon · Confidentiel` source over the screen capture. The list is `PRIVATE` at the top of the script.
- **Notifications while live**: only Twitch and OBS pop up (the bar's notification center); the rest wait in the drawer. Twitch follows, subs, gifts and raids arrive as notifications, and fill the hype meter under the stream pill.
- **Locking** (`Super + L` or idle) while live or recording switches OBS to the pause scene with the mic muted; unlocking restores both.
- **Overlay**: real audio levels for the equalizer, and `recap.json` (duration, peak viewers, follows, subs, raids) for the end scene; `127.0.0.1:4456/now-playing` reports the current `playerctl` track (status, artist, title) for the « en écoute » widget.

- **Phone dashboard**: serves only the overlay's `dashboard.html` and `config.js` on `127.0.0.1:4456`; `tailscale serve` (tailnet only) proxies `/control` to it and `/obs-ws` to OBS.

It reads the Twitch token and writes `recap.json` in the overlay project (`$OBS_OVERLAY_DIR`, default `~/Projects/OBS`).

## Window management
| Shortcut | Action |
|---|---|
| `Super + Q` | Close active window |
| `Super + F` | Toggle fullscreen |
| `Super + Space` | Toggle floating |
| `Super + ←/↓/↑/→` | Move focus left/down/up/right |
| `Super + Shift + ←/↓/↑/→` | Move window left/down/up/right |
| `Super + Ctrl + ←/↓/↑/→` | Resize window (hold to repeat) |
| `Super` + drag (mouse button 1) | Move window |
| `Super` + drag (mouse button 2) | Resize window |

## Workspaces
| Shortcut | Action |
|---|---|
| `Super + 1-9, 0` | Switch to workspace 1–10 |
| `Super + Shift + 1-9, 0` | Move active window to workspace 1–10 |

Workspace keys are bound to the physical number row, so on AZERTY press the `& é " ' ( - è _ ç à` keys without Shift.

With an external screen plugged in, workspaces 1–5 open on the laptop and 6–10 on the external screen, which sits to the laptop's left by default (`dotfiles/hypr/monitors.lua`; change it with `Super + P`). Without it, they all open on the laptop. When the external screen reconnects, its workspaces move back to it and the wallpaper is painted again (`hypr/scripts/wallpaper-apply.sh`).

## System / session
| Shortcut | Action |
|---|---|
| `Super + L` | Lock screen (the bar's, `quickshell/Lock.qml`; hyprlock when the bar isn't running). If it ever gets stuck, switch to a console with `Ctrl + Alt + F2`, log in and run `hyprctl --instance 0 dispatch 'hl.dsp.exec_cmd("hyprlock")'` |
| `Super + Escape` | Power menu: lock `L`, sign out `E`, suspend `U`, hibernate `H`, restart `R`, shut down `S`; arrows + Enter or a click work too, Escape cancels (`quickshell/Power.qml`) |
| `Super + Shift + E` | Exit Hyprland session |
| `Super + W` | Wallpaper carousel (`quickshell/WallpaperPicker.qml`): a card per image in `~/Pictures/Wallpapers`, the selected one previewed full screen behind them; arrows or scroll to move, Enter to apply (`hypr/scripts/wallpaper-menu.sh --set`). A thumbnail grid in the menu when the bar isn't running |
| `Super + H` | Keyboard shortcut list (the bar's `?` button, `hypr/scripts/keybinds-menu.sh`); again or `Esc` closes it |
| `Super + T` | Theme carousel (`quickshell/ThemePicker.qml`, `hypr/scripts/theme-menu.sh`): Catppuccin Mocha or Latte, Rosé Pine Main, Moon or Dawn, Tokyo Night, each card a small desktop in its palette; Enter applies it everywhere at once, Discord (Vencord's Quick CSS), Spotify (Spicetify, `nixOS/spotify`), Neovim, Zed, Obsidian (a `palette` CSS snippet in each vault), cava and zathura (newly opened windows) included. A menu when the bar isn't running |
| `Super + Tab` | Workspace overview (`quickshell/Overview.qml`): live miniatures of the screen's workspaces. Click a workspace to go there or a window to focus it; drag a window onto another workspace, or the empty one at the end, to move it; type to filter windows, Enter focuses the first match, Escape closes |
| `Alt + Tab` / `Alt + Shift + Tab` | Window switcher (`quickshell/Switcher.qml`): every window, most recently used first, with live thumbnails; Tab moves, letting go of Alt switches, Escape cancels |
| `Super + Shift + C` | Colour picker (`quickshell/Colors.qml`, hyprpicker): the colour is copied as hex and a panel shows it as RGB, HSL and `Qt.rgba`, the last 24 picks and the theme's palette, all a click to copy |
| `Super + K` | Productivity dashboard (`quickshell/Dashboard.qml`, also the bar's checklist button): today's numbers, a Pomodoro timer (25 min focus, 5 min breaks, 15 after four) with the week's focus time, tasks (end one with `@18:30` for a reminder with Done/Snooze), and the apps you launch most from `Super + D`. Saved in `~/.local/state/quickshell/productivity.json`. While a focus session runs, notifications are held back (the timer, reminders and critical ones still show), a card at the break says what came in, and the wallpaper clock shows the countdown |
| `Super + Shift + K` | Start/pause the focus timer (the bar's button shows the countdown) |
| `Super + Shift + W` | Hide/show the bar (`hypr/scripts/bar.sh toggle`) |
| `Super + Z` | Cycle keyboard layout |
| `Super + V` | Clipboard panel (`quickshell/Clipboard.qml`): the cliphist history with image previews, searchable; Enter copies, `Ctrl + P` pins an entry for good (`~/.local/state/quickshell/clipboard-pins.json`), Delete removes. The plain menu when the bar isn't running |
| `Super + R` | Search (`quickshell/Search.qml`): apps (most launched first), maths, unit and currency conversion (`5 km to mi`, `20 EUR in USD`; qalc), tailnet hosts to SSH into, files under `~` (fd), the Jellyfin library, and *Ask athena*. Start with `:` for emoji (`:heart`); Enter copies one |

## Screenshots
| Shortcut | Action |
|---|---|
| `Print` | Studio (`quickshell/Studio.qml`): region, window or screen (`1`–`3`), then screenshot (`Enter`) or record (`R`), mic with `M`. Shots go to `~/Pictures/Screenshots` and the clipboard, recordings (wf-recorder) to `~/Videos/Recordings`. A card in the corner then offers *Annotate* (satty), *Upload* (to mnemosyne's share, the link copied), the folder and *Delete* |
| `Super + Shift + S` | Region screenshot straight away, with the same card |
| `Super + Delete` | Screen screenshot straight away, with the same card |
| `Super + Shift + R` | Record a region; again (or the pill's *Stop*) to stop |
| `Super + X` | Draw on the screen (wayscriber): pen, lines, arrows, shapes and text over everything; `Esc` or `Super + X` again closes it |
| `Super + J` | New sticky note on the wallpaper (`quickshell/Notes.qml`): frosted, Markdown; drag its top strip to move it, its corner to resize, click to edit, pick a colour with the dots; an empty note goes away. Saved in `~/.local/state/quickshell/notes.json` |

## Media keys
No modifier — the actual hardware keys.

| Key | Action |
|---|---|
| Volume Up / Down | ±5% volume (`wpctl`, max 100%) |
| Mute | Toggle mute |
| Mic mute | Toggle microphone mute |
| Brightness Up / Down | ±5% backlight (`quickshell/scripts/osd.sh`, via `brightnessctl`; never down to 0) |
| Play/Pause, Next, Previous | Media control (via `playerctl`) |

Each change shows the bar's OSD (`quickshell/Osd.qml`) at the bottom of the focused screen: icon, level bar and percentage, gone after 1.4 s. Volume and mute changes show whatever made them (keys, the bar, pavucontrol). OBS mic mute (`Super + M`) shows there too.

## Touchpad gestures
| Gesture | Action |
|---|---|
| 4-finger swipe left / right | Previous / next workspace |

## Bar (Quickshell)
The bar is a Quickshell config in `dotfiles/quickshell/` (QML), started by `hypr/scripts/bar.sh` at login. It reloads itself when a file changes. Hover any module for a tooltip.

| Module | Click | Right-click | Scroll |
|---|---|---|---|
| Workspaces | Switch to it | — | Next / previous workspace |
| CPU (with a 48 s history graph) / RAM | btop in kitty | — | — |
| `?` | Shortcut list in the menu, read from `hypr/keybinds.lua` (`hypr/scripts/keybinds-menu.sh`) | — | — |
| Clock | Month calendar (arrows or scroll change month) | — | — |
| Weather (wttr.in) | Full forecast in kitty | Refresh | — |
| OBS live / mic | Start/stop stream · mute | Switch scene | — |
| Fleet (miniature constellation: a dot per host, blinking red when a server is down) | Constellation: hosts and services float like Obsidian's graph and can be dragged; link width and label give the latency (dashed: relayed), particles the traffic; rings show Ollama models, Jellyfin streams and downloads; two gauges around a star show its CPU (outside) and memory, and its details its disks, temperature and uptime (hosts with `metricsEnable`, alert when a disk passes 90%); events pulse into this host. Click a host for details and *Ask athena* (empty sky deselects it); *Services* lists a server's systemd services (over SSH, `scripts/fleet-units.sh`) to restart one or read its last 60 log lines (middle-click: Homepage) | Refresh | — |
| Jellyfin (film) | Continue watching / Recently added; a poster opens it in Jellyfin. Needs `~/.config/quickshell/jellyfin.json`: `{"url": "http://mnemosyne:8096", "apiKey": "…", "user": "…"}` (key from Dashboard › API Keys) | Jellyfin web | — |
| Bell | Notification drawer | Do not disturb | — |
| Network | WiFi card: the current network (signal, band and channel, link rate, address, router; a captive portal or no internet is flagged), then the networks around, saved first: click to join, a password field opens for a new secured one (wrong password said so); forget, disconnect, WiFi on/off | `nm-connection-editor` | — |
| Bluetooth | A card per paired device with its battery: click to connect or disconnect; *Scan* finds new ones to pair; Blueman button | Power on/off | — |
| Volume | Mixer: speaker and mic sliders, each with a device switcher, then a slider per app playing or recording (click its icon to mute it); pavucontrol button | Toggle mute | ±5% volume |
| Power profile | Next profile | — | — |
| Battery | The last 24 h of charge and power draw (hover for values, shaded while plugged in), battery health, and the apps using the most CPU right now | — | — |
| Tray icons | Activate | App menu | — |
| Power | Power menu | — | — |

## Menus
Every picker above ("menu") is drawn by the bar: `dotfiles/quickshell/Menu.qml`, opened by `quickshell/scripts/qmenu.sh`. That script works like `rofi -dmenu`: lines on stdin, the choice on stdout, exit 1 when cancelled, and it takes the rofi options the scripts use (`-p`, `-password`, `-no-custom`, `-format i`, `-selected-row`, `-display-columns`, `-show-icons`). Without a running bar it hands everything to rofi instead.

Type to filter (every word must match, any order), `↑`/`↓`/`Tab` or the mouse to move, `Enter` or a click to pick, `Escape` or a click outside to cancel. Entries with icons (wallpapers) show as a grid. Opening the same menu again closes it. The app launcher (`Super + D`, `qs ipc call menu apps`) is the same menu, filled from the installed `.desktop` files; names starting with what you type come first.

## Note on browser / file manager
`dotfiles/hypr/hyprland.lua` still says `brave` and `thunar` (inherited from upstream); `scripts/post-install.sh` rewrites them to `firefox` and `dolphin` when it deploys the config, which is what the tables above reflect.
