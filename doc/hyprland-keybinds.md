# Hyprland keyboard shortcuts

Pulled directly from the [43PR/dotfiles](https://github.com/43PR/dotfiles) `hypr/keybinds.conf`. `Super` is the Windows/Cmd key (`$mod`).

## Launch apps
| Shortcut | Action |
|---|---|
| `Super + T` | Open terminal (kitty) |
| `Super + D` | App launcher (rofi) |
| `Super + E` | File manager (Dolphin) |
| `Super + B` | Browser (Firefox) |
| `Super + C` | Claude Code (in kitty) |

## Controllers
| Shortcut | Action |
|---|---|
| `Super + N` | WiFi picker (rofi dmenu — `hypr/scripts/wifi-menu.sh`) |
| `Super + Shift + N` | Full network settings (`nm-connection-editor`) |
| `Super + A` | Audio mixer (`pavucontrol`) |
| `Super + Shift + B` | Bluetooth manager (`blueman-manager`) |
| `Super + Shift + L` | Idle time before the screen turns off (rofi dmenu — `hypr/scripts/screen-timeout-menu.sh`) |
| `Super + P` | Put the external screen left, right, above or below the laptop (rofi dmenu — `hypr/scripts/screen-position-menu.sh`); the choice is kept in `~/.local/state/hypr/external-position` |

## Homelab
| Shortcut | Action |
|---|---|
| `Super + S` | SSH into a tailnet machine (rofi dmenu — `hypr/scripts/ssh-menu.sh`, opens in kitty) |
| `Super + H` | Open a homelab service in the browser (rofi dmenu — `hypr/scripts/services-menu.sh`, list from Homepage on mnemosyne) |

## Streaming
| Shortcut | Action |
|---|---|
| `Super + G` | Switch the live OBS scene (rofi dmenu — `hypr/scripts/obs-scene-menu.sh`, via obs-websocket; needs OBS's WebSocket server on) |
| `Super + Shift + G` | Open the OBS control dashboard (`~/Projects/OBS/dashboard.html`) in a new browser window; OBS can't dock it on Wayland |
| `Super + M` | Mute / unmute the mic in OBS (`hypr/scripts/obs-stream.mjs mic`); state shown in waybar |

`hypr/scripts/obs-stream.mjs daemon` (started by `hyprland.lua`) runs alongside OBS:

- **Waybar stream pill**, between the clock and the status pill: `● LIVE` with duration and viewers (or `OFF`/`● REC`), then the mic. Click the first to start/stop the stream (asks first), the second to mute. Hidden while OBS is closed.
- **Privacy cover**: while a private window has focus (Discord, Obsidian, FileZilla, nm-connection-editor, OBS, Claude Code, `ssh` kitty windows, Firefox private/mail/bank/Twitch-dev tabs) or rofi is open, OBS shows the `Néon · Confidentiel` source over the screen capture. The list is `PRIVATE` at the top of the script.
- **Notifications while live**: mako's `stream` mode hides everything except Twitch and OBS; Twitch follows, subs, gifts and raids arrive as notifications.
- **Locking** (`Super + L` or idle) while live or recording switches OBS to the pause scene with the mic muted; unlocking restores both.
- **Overlay**: real audio levels for the equalizer, and `recap.json` (duration, peak viewers, follows, subs, raids) for the end scene.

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
| `Super + L` | Lock screen (hyprlock; swaylock inside VirtualBox) |
| `Super + Escape` | Logout menu (wlogout) |
| `Super + Shift + E` | Exit Hyprland session |
| `Super + W` | Wallpaper picker (rofi, from `~/Pictures/Wallpapers`) |
| `Super + Shift + W` | Toggle waybar on/off |
| `Super + Z` | Cycle keyboard layout |
| `Super + V` | Clipboard history picker |

## Screenshots
| Shortcut | Action |
|---|---|
| `Super + Delete` | Full screenshot → `~/Pictures/` |
| `Print` or `Super + Shift + S` | Region screenshot (drag-select) → `~/Pictures/` |

## Media keys
No modifier — the actual hardware keys.

| Key | Action |
|---|---|
| Volume Up / Down | ±5% volume |
| Mute | Toggle mute |
| Mic mute | Toggle microphone mute |
| Brightness Up / Down | ±5% backlight (via `brightnessctl`) |
| Play/Pause, Next, Previous | Media control (via `playerctl`) |

## Touchpad gestures
| Gesture | Action |
|---|---|
| 4-finger swipe left / right | Previous / next workspace |

## Waybar clicks
| Module | Click | Right-click | Scroll |
|---|---|---|---|
| Workspaces | Switch to it | — | Next / previous workspace |
| `?` (left of the clock) | Shortcut list in rofi, read from `hypr/keybinds.lua` (`hypr/scripts/keybinds-menu.sh`); click again to close | — | — |
| Weather (wttr.in) | Full forecast in kitty | Refresh | — |
| Network | WiFi picker | `nm-connection-editor` | — |
| Bluetooth | `blueman-manager` | — | — |
| Volume | `pavucontrol` | Toggle mute | ±5% volume |
| Power | `wlogout` | — | — |

## Note on browser / file manager
`dotfiles/hypr/hyprland.lua` still says `brave` and `thunar` (inherited from upstream); `scripts/post-install.sh` rewrites them to `firefox` and `dolphin` when it deploys the config, which is what the tables above reflect.
