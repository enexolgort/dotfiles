#!/usr/bin/env bash
# Run after `nixos-rebuild switch`: steps NixOS can't do declaratively.

set -euo pipefail

# Writes into $HOME; as root, every config would land in /root.
if [ "$(id -u)" -eq 0 ]; then
  echo "!! Don't run post-install.sh as root — it deploys configs into \$HOME ($HOME)." >&2
  echo "   Run it as your normal user; it uses sudo where needed:" >&2
  echo "     cd ~/dotFiles && ./scripts/post-install.sh" >&2
  exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
CURRENT_HOST="$(hostname)"
VARS_FILE="$REPO_ROOT/nixOS/hosts/$CURRENT_HOST/vars.nix"

if [ -f "$VARS_FILE" ]; then
  USERNAME="$(nix --extra-experimental-features 'nix-command' eval --raw --file "$VARS_FILE" username)"
else
  echo "!! Could not find $VARS_FILE (this machine's hostname is '$CURRENT_HOST' — does hosts/$CURRENT_HOST/ exist in the repo?), falling back to \$USER ($USER)"
  USERNAME="$USER"
fi

echo "==> Enabling linger for $USERNAME (keeps user services, e.g. the Emacs daemon, running without an active login session)"
sudo loginctl enable-linger "$USERNAME"

# --- Doom Emacs: deploy dotfiles/doom, then sync.
DOOM_BIN="$HOME/.config/emacs/bin/doom"
DOOM_CONF="$HOME/.config/doom"
DOOM_SRC_DIR="$REPO_ROOT/dotfiles/doom"

# `doom install` itself runs from home.nix's activation script.
if [ -x "$DOOM_BIN" ]; then
  if [ -d "$DOOM_SRC_DIR" ]; then
    echo "==> Deploying tracked Doom config from $DOOM_SRC_DIR to $DOOM_CONF"
    mkdir -p "$DOOM_CONF"
    for f in init.el config.el packages.el; do
      if [ -f "$DOOM_SRC_DIR/$f" ]; then
        cp "$DOOM_SRC_DIR/$f" "$DOOM_CONF/$f"
        echo "    copied $f"
      fi
    done
    # Rosé Pine for Doom (hypr/scripts/theme-apply.sh); Doom loads $DOOMDIR/themes.
    if [ -d "$DOOM_SRC_DIR/themes" ]; then
      cp -r "$DOOM_SRC_DIR/themes" "$DOOM_CONF/"
      echo "    copied themes/"
    fi
  else
    echo "!! No doom/ folder found at $DOOM_SRC_DIR — leaving \$DOOM_CONF as-is"
    echo "   (run 'mkdir ~/dotfiles/dotfiles/doom && cp ~/.config/doom/*.el ~/dotfiles/dotfiles/doom/' to start tracking it)"
  fi

  echo "==> Running 'doom sync' to install/update packages and apply config"
  # A failed sync (e.g. an upstream package repo change) must not skip the
  # herdr and desktop steps below.
  "$DOOM_BIN" sync \
    || echo "!! 'doom sync' failed - run 'doom sync' again once fixed, continuing with the rest"
else
  echo "!! $DOOM_BIN not found — Emacs/Doom may not have been cloned yet."
  echo "   Run 'sudo nixos-rebuild switch' again first, or check ~/.config/emacs exists."
fi

echo "==> Done."
echo

# --- herdr-core (every host): lets herdr on another device add this one
# as a machine. Static binary, so it needs no nix-ld.
HC_INSTALL="curl -fsSL https://releases.herdr.dev/core/install.sh | sh"
if [ -e "$HOME/.local/bin/herdr-core" ]; then
  echo "==> herdr-core already installed, update it with: hc update"
else
  echo "==> Installing herdr-core: $HC_INSTALL"
  sh -c "$HC_INSTALL" || echo "!! herdr-core install failed - rerun: $HC_INSTALL"
fi
echo

# --- herdr desktop app (herdrEnable hosts): upstream installer, which puts
# herdr-app and herdr-core (hc) under ~/.local. Re-run it to update.
HERDR_ENABLE="false"
if [ -f "$VARS_FILE" ]; then
  HERDR_ENABLE="$(nix --extra-experimental-features 'nix-command' eval --file "$VARS_FILE" herdrEnable 2>/dev/null || echo "false")"
fi

HERDR_INSTALL="curl -fsSL https://releases.herdr.dev/app/install.sh | sh"
if [ "$HERDR_ENABLE" = "true" ]; then
  if [ -e "$HOME/.local/bin/herdr-app" ]; then
    echo "==> herdr app already installed, update it with: $HERDR_INSTALL"
  else
    echo "==> Installing the herdr app: $HERDR_INSTALL"
    sh -c "$HERDR_INSTALL" || echo "!! herdr install failed - rerun: $HERDR_INSTALL"
  fi
  if [ -d "$REPO_ROOT/dotfiles/herdr" ]; then
    mkdir -p "$HOME/.config/herdr"
    cp -r "$REPO_ROOT/dotfiles/herdr/." "$HOME/.config/herdr/"
    echo "==> Deployed tracked herdr config to $HOME/.config/herdr"
  fi
  # The app owns settings.json (Settings window writes it), so only the theme
  # key is set; a theme picked in the app's theme menu still overrides it.
  if [ -d "$REPO_ROOT/dotfiles/herdr-app" ]; then
    HERDR_APP_DIR="$HOME/.config/herdr-app"
    mkdir -p "$HERDR_APP_DIR"
    cp -r "$REPO_ROOT/dotfiles/herdr-app/." "$HERDR_APP_DIR/"
    HERDR_SETTINGS="$HERDR_APP_DIR/settings.json"
    [ -s "$HERDR_SETTINGS" ] || echo '{}' >"$HERDR_SETTINGS"
    tmp="$(mktemp)"
    if jq '.theme = "catppuccin-mocha"' "$HERDR_SETTINGS" >"$tmp"; then
      mv "$tmp" "$HERDR_SETTINGS"
      echo "==> herdr app theme: catppuccin-mocha"
    else
      rm -f "$tmp"
      echo "!! could not set the herdr app theme in $HERDR_SETTINGS"
    fi
  fi
  echo
fi

# --- Claude Code (claudeEnable, on by default in defaults.nix): native
# installer into ~/.local/bin. It keeps itself updated after that.
DEFAULTS_FILE="$REPO_ROOT/nixOS/hosts/defaults.nix"
CLAUDE_ENABLE="true"
if [ -f "$VARS_FILE" ]; then
  CLAUDE_ENABLE="$(nix --extra-experimental-features 'nix-command' eval --impure \
    --expr "((import $DEFAULTS_FILE) // (import $VARS_FILE)).claudeEnable" 2>/dev/null || echo "true")"
fi

CLAUDE_INSTALL="curl -fsSL https://claude.ai/install.sh | bash"
if [ "$CLAUDE_ENABLE" = "true" ]; then
  if [ -e "$HOME/.local/bin/claude" ]; then
    echo "==> Claude Code already installed ($HOME/.local/bin/claude)"
  else
    echo "==> Installing Claude Code: $CLAUDE_INSTALL"
    bash -c "$CLAUDE_INSTALL" || echo "!! Claude Code install failed - rerun: $CLAUDE_INSTALL"
  fi
  echo
fi

# --- Hermes Agent (hermesAgentEnable): Nous Research's upstream installer
# into ~/.hermes, with the hermes command in ~/.local/bin. Headless: no
# Chromium (SearXNG covers web search) and no computer-use driver.
HERMES_AGENT_ENABLE="false"
if [ -f "$VARS_FILE" ]; then
  HERMES_AGENT_ENABLE="$(nix --extra-experimental-features 'nix-command' eval --impure \
    --expr "((import $DEFAULTS_FILE) // (import $VARS_FILE)).hermesAgentEnable" 2>/dev/null || echo "false")"
fi

HERMES_INSTALL="curl -fsSL https://hermes-agent.nousresearch.com/install.sh | bash -s -- --non-interactive --skip-browser --skip-computer-use"
if [ "$HERMES_AGENT_ENABLE" = "true" ]; then
  # The installer writes this marker as its last step; the hermes command
  # appears earlier, so it alone doesn't mean the install finished.
  if [ -e "$HOME/.hermes/hermes-agent/.hermes-bootstrap-complete" ]; then
    echo "==> Hermes Agent already installed, update it with: hermes update"
  else
    echo "==> Installing Hermes Agent: $HERMES_INSTALL"
    if bash -c "$HERMES_INSTALL"; then
      echo "   Point it at Ollama with: hermes setup"
      echo "   (custom endpoint http://127.0.0.1:11434/v1, no API key, context 65536)"
    else
      echo "!! Hermes Agent install failed - rerun: $HERMES_INSTALL"
    fi
  fi
  echo
fi

# --- Desktop configs (desktop hosts only). Idempotent.
DOTFILES_STAGING="$REPO_ROOT/dotfiles"

DESKTOP_ENABLE="false"
if [ -f "$VARS_FILE" ]; then
  DESKTOP_ENABLE="$(nix --extra-experimental-features 'nix-command' eval --file "$VARS_FILE" desktopEnable 2>/dev/null || echo "false")"
fi

if [ "$DESKTOP_ENABLE" = "true" ]; then
  if [ -d "$DOTFILES_STAGING" ]; then
    mkdir -p "$HOME/.config"
    for dir in "$DOTFILES_STAGING"/*/; do
      name="$(basename "$dir")"
      # Deployed above.
      if [ "$name" = "doom" ] || [ "$name" = "herdr" ] || [ "$name" = "herdr-app" ]; then
        continue
      fi
      echo "==> Deploying tracked $name config from $dir to $HOME/.config/$name"
      mkdir -p "$HOME/.config/$name"
      cp -r "$dir." "$HOME/.config/$name/"
      echo "    copied $name"
    done

    if [ -d "$HOME/.config/hypr/scripts" ]; then
      find "$HOME/.config/hypr/scripts" -type f -exec chmod +x {} \;
    fi
    if [ -d "$HOME/.config/quickshell/scripts" ]; then
      find "$HOME/.config/quickshell/scripts" -type f -exec chmod +x {} \;
    fi
    # The login screen's copy of the wallpaper and colours (quickshellGreeterEnable).
    "$HOME/.config/hypr/scripts/greeter-sync.sh" || true
    # waybar, gsimplecal, swayosd, wlogout, mako and swaylock were replaced by
    # the quickshell bar or dropped; remove the copies earlier runs deployed.
    rm -rf "$HOME/.config/waybar" "$HOME/.config/gsimplecal" "$HOME/.config/swayosd" "$HOME/.config/wlogout" \
      "$HOME/.config/mako" "$HOME/.config/swaylock"

    # --- Replace leftovers from the upstream dotfiles (43PR/dotfiles).
    grep -rl "/home/rp34" "$HOME/.config/hypr" 2>/dev/null | while read -r f; do
      sed -i "s|/home/rp34|$HOME|g" "$f"
    done

    HYPR_CONF_FILE="$HOME/.config/hypr/hyprland.lua"
    if [ -f "$HYPR_CONF_FILE" ]; then
      sed -i 's/fileManager = "thunar"/fileManager = "dolphin"/' "$HYPR_CONF_FILE"
      sed -i 's/browser    = "brave"/browser    = "firefox"/' "$HYPR_CONF_FILE"
      # Arch-only polkit path.
      sed -i '/polkit-kde-authentication-agent/d' "$HYPR_CONF_FILE"
      # awww -> hyprpaper (configured via hyprpaper.conf below).
      sed -i 's/hl.exec_cmd("awww-daemon")/hl.exec_cmd("hyprpaper")/' "$HYPR_CONF_FILE"
      sed -i '/awww img/d' "$HYPR_CONF_FILE"
      sed -i 's/kb_layout = "us,latam"/kb_layout = "fr"/' "$HYPR_CONF_FILE"
    fi

    # Fill the copied *.tmpl colour templates with the saved theme
    # (Super+T picks one; Catppuccin Mocha by default).
    "$HOME/.config/hypr/scripts/theme-apply.sh" "" --no-reload \
      && echo "    theme: $(cat "${XDG_STATE_HOME:-$HOME/.local/state}/theme")"

    # --- athena's spoken voice (quickshell/Briefing.qml, S): a Piper model,
    # too big to track. Saved as voice.onnx, whichever it is; to change it,
    # delete it and rerun with e.g. PIPER_VOICE=en_US-lessac-medium.
    PIPER_DIR="$HOME/.local/share/piper"
    if [ ! -f "$PIPER_DIR/voice.onnx" ]; then
      voice="${PIPER_VOICE:-en_GB-alba-medium}"
      lang="${voice%%-*}"
      rest="${voice#*-}"
      url="https://huggingface.co/rhasspy/piper-voices/resolve/main/${lang%%_*}/$lang/${rest%-*}/${rest##*-}/$voice.onnx"
      mkdir -p "$PIPER_DIR"
      if curl -fsSL -o "$PIPER_DIR/voice.onnx.json" "$url.json" && curl -fsSL -o "$PIPER_DIR/voice.onnx.part" "$url"; then
        mv "$PIPER_DIR/voice.onnx.part" "$PIPER_DIR/voice.onnx"
        echo "==> Downloaded the Piper voice $voice to $PIPER_DIR"
      else
        echo "!! Piper voice download failed: $url"
      fi
    fi

    RULES_CONF_FILE="$HOME/.config/hypr/rules.lua"
    if [ -f "$RULES_CONF_FILE" ]; then
      sed -i 's/|thunar|/|dolphin|/' "$RULES_CONF_FILE"
    fi

    # --- Wallpaper. Override with WALLPAPER=pine.jpg; falls back to the
    # first image. hyprpaper >= 0.8 syntax; empty monitor = every output.
    WALLPAPER="${WALLPAPER:-flowers-21.png}"
    WALLPAPER_DIR="$HOME/Pictures/Wallpapers"
    if [ -d "$REPO_ROOT/images" ]; then
      mkdir -p "$WALLPAPER_DIR"
      find "$REPO_ROOT/images" -maxdepth 1 -type f \( -iname "*.png" -o -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.webp" \) \
        -exec cp -u {} "$WALLPAPER_DIR/" \;
      echo "==> Copied wallpapers from $REPO_ROOT/images to $WALLPAPER_DIR"
    fi

    WALLPAPER_PATH="$WALLPAPER_DIR/$WALLPAPER"
    if [ ! -f "$WALLPAPER_PATH" ]; then
      WALLPAPER_PATH="$(find "$WALLPAPER_DIR" -maxdepth 1 -type f \( -iname "*.png" -o -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.webp" \) 2>/dev/null | sort | head -1)"
    fi
    if [ -n "$WALLPAPER_PATH" ]; then
      mkdir -p "$HOME/.config/hypr"
      cat > "$HOME/.config/hypr/hyprpaper.conf" << EOF
# Written by scripts/post-install.sh — edit WALLPAPER there, not here.
splash = false

wallpaper {
    monitor =
    path = $WALLPAPER_PATH
    fit_mode = cover
}
EOF
      echo "    wrote hyprpaper.conf pointing at $WALLPAPER_PATH"
    fi
  else
    echo "!! No dotfiles/ folder found at $DOTFILES_STAGING — leaving ~/.config as-is"
    echo "   (create ~/dotfiles/dotfiles/hypr/ etc. to start tracking your Hyprland config)"
  fi
fi

echo
echo "Still manual (not scriptable, need interactive input):"
echo "  - sudo tailscale up --ssh        # one-time tailnet login"
echo "  - passwd                          # replace the initial placeholder password"
echo "  - sudo smbpasswd -a $USERNAME     # only if you're using the Samba share"