# Spotify patched by Spicetify at build time, with its colors.css pointing at
# a file theme-apply.sh renders, so the palette follows the theme without a
# rebuild. If Spicetify can't patch a new Spotify, the stock one is kept.
{
  spotify,
  spicetify-cli,
  colorsPath,
}:
spotify.overrideAttrs (prev: {
  nativeBuildInputs = prev.nativeBuildInputs ++ [spicetify-cli];
  postInstall =
    (prev.postInstall or "")
    + ''
      export HOME="$TMPDIR/home" XDG_CONFIG_HOME="$TMPDIR/config"
      cfg="$XDG_CONFIG_HOME/spicetify"
      theme="$cfg/Themes/palette"
      mkdir -p "$HOME" "$theme"
      # replace_colors needs a scheme; the real colours come from colorsPath.
      printf '[base]\ntext = ffffff\n' >"$theme/color.ini"
      : >"$theme/user.css"
      cp ${./theme.js} "$theme/theme.js"
      touch "$TMPDIR/prefs"

      work="$TMPDIR/spotify"
      cp -r "$out/share/spotify" "$work"
      chmod -R u+w "$work"
      if spicetify config spotify_path "$work" prefs_path "$TMPDIR/prefs" \
           current_theme palette color_scheme base \
           inject_css 1 replace_colors 1 inject_theme_js 1 overwrite_assets 0 \
           check_spicetify_update 0 >/dev/null \
         && spicetify backup apply -n -q >/dev/null \
         && [ -f "$work/Apps/xpui/colors.css" ]; then
        ln -sf ${colorsPath} "$work/Apps/xpui/colors.css"
        rm -rf "$out/share/spotify/Apps"
        cp -r "$work/Apps" "$out/share/spotify/Apps"
      else
        echo "spotify: Spicetify could not patch this Spotify; keeping it stock" >&2
      fi
    '';
})
