#!/usr/bin/env bash
# Applies a theme from ~/.config/hypr/themes: fills every *.tmpl in the app
# configs with its palette, points Doom, Neovim, herdr, GTK and Qt/KDE apps at
# the matching theme, writes Discord, Spotify, Zed and Obsidian colours, then reloads whatever is running. Usage: theme-apply.sh [name] [--no-reload]
# (no name = the saved one, so post-install.sh can re-render after a copy).

set -u

THEMES="$HOME/.config/hypr/themes"
STATE="${XDG_STATE_HOME:-$HOME/.local/state}/theme"
APPS="hypr quickshell rofi kitty btop cava zathura"

name="${1:-$(cat "$STATE" 2>/dev/null)}"
name="${name:-catppuccin-mocha}"
reload=1
[ "${2:-}" = "--no-reload" ] && reload=0

palette="$THEMES/$name.theme"
[ -r "$palette" ] || { echo "theme-apply: no theme '$name' in $THEMES" >&2; exit 1; }

get() { sed -n "s/^$1=//p" "$palette"; }

# {{slot}} -> #rrggbb, {{slot:hex}} -> rrggbb, {{slot:rgb}} -> r, g, b
sedscript="$(mktemp)"
trap 'rm -f "$sedscript"' EXIT
while IFS='=' read -r key value; do
    case "$key" in '' | \#*) continue ;; esac
    case "$value" in
        \#??????)
            hex="${value#\#}"
            printf 's|{{%s:hex}}|%s|g\n' "$key" "$hex"
            printf 's|{{%s:rgb}}|%d, %d, %d|g\n' "$key" "0x${hex:0:2}" "0x${hex:2:2}" "0x${hex:4:2}"
            ;;
    esac
    printf 's|{{%s}}|%s|g\n' "$key" "$value"
done <"$palette" >"$sedscript"

for app in $APPS; do
    [ -d "$HOME/.config/$app" ] || continue
    find "$HOME/.config/$app" -name '*.tmpl' -type f | while read -r tmpl; do
        out="${tmpl%.tmpl}"
        sed -f "$sedscript" "$tmpl" >"$out.new" && mv "$out.new" "$out"
        if grep -q '{{' "$out"; then
            echo "theme-apply: unfilled slot in $out: $(grep -o '{{[^}]*}}' "$out" | sort -u | tr '\n' ' ')" >&2
        fi
    done
done

# Qt/KDE apps (Dolphin…): kdeglobals, rendered in hypr/themes above. Older
# setups had it as a home-manager link into the read-only store.
if [ -f "$THEMES/kdeglobals" ]; then
    rm -f "$HOME/.config/kdeglobals"
    cp "$THEMES/kdeglobals" "$HOME/.config/kdeglobals"
fi

# Discord (Vencord build): written in place, not replaced, because Vencord
# watches the file itself and recolours a running Discord on change.
if [ -f "$THEMES/discord.css" ]; then
    mkdir -p "$HOME/.config/Vencord/settings"
    cat "$THEMES/discord.css" >"$HOME/.config/Vencord/settings/quickCss.css"
fi

# Spotify (Spicetify build, nixOS/spotify): its colors.css links here, and a
# script inside it reloads the stylesheet when this changes.
if [ -f "$THEMES/spotify.css" ]; then
    mkdir -p "$HOME/.local/state/spotify-theme"
    cat "$THEMES/spotify.css" >"$HOME/.local/state/spotify-theme/colors.css"
fi

# Zed reloads ~/.config/zed/themes by itself; settings.json picks "Palette".
if [ -f "$THEMES/zed.json" ] && [ -d "$HOME/.config/zed" ]; then
    appearance=dark
    [ "$(get color_scheme)" = prefer-light ] && appearance=light
    mkdir -p "$HOME/.config/zed/themes"
    sed "s/\"appearance\": \"dark\"/\"appearance\": \"$appearance\"/" "$THEMES/zed.json" \
        >"$HOME/.config/zed/themes/palette.json"
fi

# Obsidian: a palette snippet in every vault it knows. Obsidian rereads
# snippets live; appearance.json (enabling it, light/dark base) only changes
# when it needs to, since Obsidian also writes that file.
OBS_JSON="$HOME/.config/obsidian/obsidian.json"
if [ -f "$THEMES/obsidian.css" ] && [ -f "$OBS_JSON" ] && command -v jq >/dev/null; then
    obs_base=obsidian
    [ "$(get color_scheme)" = prefer-light ] && obs_base=moonstone
    jq -r '.vaults[]?.path' "$OBS_JSON" | while read -r vault; do
        [ -d "$vault/.obsidian" ] || continue
        mkdir -p "$vault/.obsidian/snippets"
        cat "$THEMES/obsidian.css" >"$vault/.obsidian/snippets/palette.css"
        look="$vault/.obsidian/appearance.json"
        [ -f "$look" ] || echo '{}' >"$look"
        tmp="$(mktemp)"
        if jq --arg b "$obs_base" '.theme = $b | .enabledCssSnippets = (((.enabledCssSnippets // []) - ["palette"]) + ["palette"])' "$look" >"$tmp" \
            && ! cmp -s <(jq -S . "$look") <(jq -S . "$tmp"); then
            cat "$tmp" >"$look"
        fi
        rm -f "$tmp"
    done
fi

# GTK 3 follows the gsettings theme name, live on Wayland. GTK 4 ignores it
# but loads ~/.config/gtk-4.0/gtk.css, so that imports the theme's CSS.
gtk_theme="$(get gtk_theme)"
if command -v dconf >/dev/null; then
    dconf write /org/gnome/desktop/interface/gtk-theme "'$gtk_theme'"
    dconf write /org/gnome/desktop/interface/icon-theme "'$(get gtk_icons)'"
    # libadwaita apps only follow this light/dark switch.
    dconf write /org/gnome/desktop/interface/color-scheme "'$(get color_scheme)'"
fi
for dir in "$HOME/.local/share/themes" "/etc/profiles/per-user/$USER/share/themes" /run/current-system/sw/share/themes; do
    css="$dir/$gtk_theme/gtk-4.0/gtk.css"
    if [ -r "$css" ]; then
        mkdir -p "$HOME/.config/gtk-4.0"
        rm -f "$HOME/.config/gtk-4.0/gtk.css"
        printf '/* Written by hypr/scripts/theme-apply.sh (%s). */\n@import url("file://%s");\n' \
            "$name" "$(readlink -f "$css")" >"$HOME/.config/gtk-4.0/gtk.css"
        break
    fi
done

# Doom: config.el loads theme.el when it exists.
DOOM_DIR="$HOME/.config/doom"
if [ -d "$DOOM_DIR" ]; then
    {
        printf ";; Written by hypr/scripts/theme-apply.sh (%s).\n" "$name"
        flavor="$(get doom_flavor)"
        [ -n "$flavor" ] && printf "(setq catppuccin-flavor '%s)\n" "$flavor"
        printf "(setq doom-theme '%s)\n" "$(get doom_theme)"
    } >"$DOOM_DIR/theme.el"
fi

# Neovim (LazyVim): its colorscheme, as a plugin spec LazyVim merges in.
# Catppuccin and Tokyo Night ship with LazyVim; Rosé Pine is added here.
NVIM_DIR="$HOME/.config/nvim"
nvim_scheme="$(get nvim_colorscheme)"
if [ -d "$NVIM_DIR/lua/plugins" ] && [ -n "$nvim_scheme" ]; then
    cat >"$NVIM_DIR/lua/plugins/theme.lua" <<EOF
-- Written by hypr/scripts/theme-apply.sh ($name).
return {
  { "rose-pine/neovim", name = "rose-pine", lazy = true },
  { "LazyVim/LazyVim", opts = { colorscheme = "$nvim_scheme" } },
}
EOF
fi

# herdr (terminal UI): only the [theme] name.
HERDR_TOML="$HOME/.config/herdr/config.toml"
if [ -f "$HERDR_TOML" ]; then
    sed -i "/^\[theme\]/,/^\[/ s/^name = .*/name = \"$(get herdr_tui)\"/" "$HERDR_TOML"
fi

# herdr desktop app: it owns settings.json, so only the theme key changes.
HERDR_SETTINGS="$HOME/.config/herdr-app/settings.json"
herdr_app="$(get herdr_app)"
if [ -f "$HERDR_SETTINGS" ] && command -v jq >/dev/null; then
    tmp="$(mktemp)"
    if jq --arg t "$herdr_app" '.theme = $t' "$HERDR_SETTINGS" >"$tmp"; then
        mv "$tmp" "$HERDR_SETTINGS"
    else
        rm -f "$tmp"
    fi
fi

# btop writes btop.conf itself on exit, so only its theme lines change.
BTOP_CONF="$HOME/.config/btop/btop.conf"
if [ -f "$HOME/.config/btop/themes/palette.theme" ]; then
    if [ -f "$BTOP_CONF" ]; then
        sed -i 's|^color_theme = .*|color_theme = "palette"|; s|^theme_background = .*|theme_background = false|' "$BTOP_CONF"
    else
        printf 'color_theme = "palette"\ntheme_background = false\n' >"$BTOP_CONF"
    fi
fi

mkdir -p "$(dirname "$STATE")"
printf '%s\n' "$name" >"$STATE"

# The login screen's copy of the colours (nixOS/greeter).
"$HOME/.config/hypr/scripts/greeter-sync.sh" &

[ "$reload" = 1 ] || exit 0

# kitty rereads its config on SIGUSR1; NixOS wraps it (.kitty-wrapped), so
# match the command line.
pkill -USR1 -f '^(/[^ ]*/)?kitty( |$)'
# btop rereads its config, theme included, on SIGUSR2; cava rereads its colours.
pkill -USR2 -x btop
pkill -USR2 -x cava
# Running Neovims listen on a socket each.
if [ -n "$nvim_scheme" ] && command -v nvim >/dev/null; then
    for sock in "${XDG_RUNTIME_DIR:-/tmp}"/nvim.*.0; do
        [ -S "$sock" ] && timeout 2 nvim --server "$sock" --remote-expr "execute('silent! colorscheme $nvim_scheme')" >/dev/null 2>&1
    done
fi
# Quickshell restarts rather than reloads: a reloaded instance sometimes
# loses every app icon after a theme change (launcher icons go generic), and
# no narrower trigger (icon theme name, kdeglobals rewrite) reproduced it.
"$HOME/.config/hypr/scripts/bar.sh" restart
# KDE apps reread kdeglobals on this signal (0 = palette changed).
dbus-send --session --type=signal /KGlobalSettings org.kde.KGlobalSettings.notifyChange int32:0 int32:0 2>/dev/null
if pgrep -x herdr-app >/dev/null; then
    herdr-app "do" app.theme "{\"name\":\"$herdr_app\"}" >/dev/null 2>&1
fi
command -v herdr >/dev/null && herdr server reload-config >/dev/null 2>&1
if emacsclient -e t >/dev/null 2>&1; then
    emacsclient -e "(progn (load (expand-file-name \"theme.el\" doom-user-dir) t t)
                           (mapc #'disable-theme custom-enabled-themes)
                           (load-theme doom-theme t))" >/dev/null 2>&1
fi

notify-send -a "Theme" "Theme: $(get label)"
