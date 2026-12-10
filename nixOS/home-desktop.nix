# home-manager config for desktopEnable hosts.
{
  pkgs,
  lib,
  vars,
  ...
}: {
  home.packages = [
    pkgs.curl # quickshell/scripts/fleet-status.sh
    pkgs.piper-tts # quickshell/Briefing.qml reads the briefing aloud
    pkgs.poppler-utils # pdftotext, for PDFs fed to the owl (quickshell/scripts/owl-feed.py)
    # GTK themes for hypr/themes/*.theme (gtk_theme).
    (pkgs.catppuccin-gtk.override {
      variant = "mocha";
      accents = ["mauve"];
    })
    (pkgs.catppuccin-gtk.override {
      variant = "latte";
      accents = ["mauve"];
    })
    pkgs.rose-pine-gtk-theme
    pkgs.tokyonight-gtk-theme
    # Papirus-Dark/-Light for gtk_icons.
    (pkgs.catppuccin-papirus-folders.override {
      flavor = "mocha";
      accent = "mauve";
    })
  ];

  # Only ships in 32/48/64/96/128 px; other sizes get blurry.
  home.pointerCursor = {
    name = "Posy_Cursor";
    package = pkgs.posy-cursors;
    size = 32;
    gtk.enable = true;
    x11.enable = true;
  };

  # No theme, icons or dark preference here: hypr/scripts/theme-apply.sh sets
  # them (gsettings, gtk-4.0/gtk.css, kdeglobals). home-manager activates on
  # every boot, so anything set here would undo a light theme.
  gtk = {
    enable = true;
    # home-manager warns until this is set explicitly.
    gtk4.theme = null;
  };
  # The bar's bluetooth module replaces blueman's tray icon.
  dconf.settings."org/blueman/general".plugin-list = ["!StatusNotifierItem"];

  # force: apps rewrite mimeapps.list, which would otherwise break activation.
  xdg.mimeApps = {
    enable = true;
    defaultApplications = let
      browser = "firefox.desktop";
      images = "org.kde.gwenview.desktop";
      media = "mpv.desktop";
    in {
      "inode/directory" = "org.kde.dolphin.desktop";
      "text/html" = browser;
      "x-scheme-handler/http" = browser;
      "x-scheme-handler/https" = browser;
      "x-scheme-handler/about" = browser;
      "x-scheme-handler/unknown" = browser;
      "application/pdf" = "org.pwmt.zathura.desktop";
      "text/plain" = "nvim.desktop";
      "image/png" = images;
      "image/jpeg" = images;
      "image/gif" = images;
      "image/webp" = images;
      "image/svg+xml" = images;
      "image/x-exr" = "tev.desktop";
      "video/mp4" = media;
      "video/webm" = media;
      "video/x-matroska" = media;
      "audio/mpeg" = media;
      "audio/flac" = media;
      "audio/ogg" = media;
    };
  };
  xdg.configFile."mimeapps.list".force = true;

  # KService builds its app list from applications.menu, which only Plasma
  # ships; without it Dolphin can't open files or offer "Open with"
  # (NixOS/nixpkgs#409986).
  xdg.configFile."menus/applications.menu" = {
    force = true;
    text = ''
      <!DOCTYPE Menu PUBLIC "-//freedesktop//DTD Menu 1.0//EN" "http://www.freedesktop.org/standards/menu-spec/menu-1.0.dtd">
      <Menu>
        <Name>Applications</Name>
        <DefaultAppDirs/>
        <DefaultDirectoryDirs/>
        <Include><All/></Include>
      </Menu>
    '';
  };

  # The nixpkgs package ships no .desktop file, so rofi wouldn't list it.
  xdg.desktopEntries.beeref = lib.mkIf (builtins.elem "beeref" (vars.extraPackages or [])) {
    name = "BeeRef";
    genericName = "Reference Image Viewer";
    exec = "beeref %F";
    icon = "${pkgs.beeref}/${pkgs.python3.sitePackages}/beeref/assets/logo.png";
    categories = ["Graphics" "Viewer"];
  };

  # networkmanagerapplet stays for nm-connection-editor, but its tray icon
  # duplicates the bar's network module.
  xdg.configFile."autostart/nm-applet.desktop".text = ''
    [Desktop Entry]
    Type=Application
    Name=NetworkManager Applet
    Hidden=true
  '';

  # Never overwrites an existing ~/.config/nvim.
  home.activation.installLazyVim = lib.hm.dag.entryAfter ["writeBoundary"] ''
    NVIM_CONF="$HOME/.config/nvim"

    if [ ! -d "$NVIM_CONF" ]; then
      $DRY_RUN_CMD ${pkgs.git}/bin/git clone --depth 1 \
        https://github.com/LazyVim/starter "$NVIM_CONF" \
        || echo "LazyVim starter clone failed — run it manually as the ${vars.username} user"
      $DRY_RUN_CMD rm -rf "$NVIM_CONF/.git"
    fi
  '';
}
