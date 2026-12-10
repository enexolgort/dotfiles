# Hyprland desktop (desktopEnable). programs.hyprland already brings polkit,
# the Hyprland portal, graphics drivers, fonts, dconf and XWayland.
{
  config,
  pkgs,
  lib,
  vars,
  ...
}:
lib.mkIf vars.desktopEnable {
  programs.hyprland.enable = true;

  # Without this, SDDM's default "Hyprland (uwsm-managed)" session fails
  # instantly (wayland-session-bindpid exit status 5, black screen).
  programs.hyprland.withUWSM = true;

  # The module (not just the package) adds the PAM service hyprlock needs to unlock.
  programs.hyprlock.enable = true;
  # The hyprlock module also starts hypridle as a user service, with a PATH
  # missing brightnessctl. hyprland.lua already runs hypridle; two copies dim
  # and blank the screens twice.
  services.hypridle.enable = lib.mkForce false;

  # The Catppuccin theme is Qt6, so SDDM must be the Qt6 build. The module
  # asserts xserver or wayland is enabled; there is no X server here.
  services.displayManager.sddm.enable = true;
  services.displayManager.sddm.wayland.enable = true;
  services.displayManager.sddm.package = pkgs.kdePackages.sddm;
  services.displayManager.sddm.theme = "catppuccin-mocha-mauve";

  # Boot splash instead of kernel and systemd text. The initrd can't follow the
  # theme switcher, so it's the default theme's colours.
  boot.plymouth = {
    enable = true;
    theme = "catppuccin-mocha";
    themePackages = [(pkgs.catppuccin-plymouth.override {variant = "mocha";})];
  };
  boot.consoleLogLevel = 3;
  boot.initrd.verbose = false;
  boot.kernelParams = ["quiet" "splash" "udev.log_level=3" "systemd.show_status=auto"];

  # The Hyprland portal has no file chooser; use the GTK one.
  xdg.portal = {
    enable = true;
    extraPortals = [pkgs.xdg-desktop-portal-gtk];
    config.hyprland = {
      default = ["hyprland" "gtk"];
      "org.freedesktop.impl.portal.FileChooser" = ["gtk"];
    };
  };

  programs.obs-studio = {
    enable = true;
    # Without cudaSupport the obs wrapper's LD_LIBRARY_PATH lacks the driver
    # dir, so NVENC fails with "Cannot load libnvidia-encode.so.1".
    package = lib.mkIf vars.nvidiaEnable (pkgs.obs-studio.override {cudaSupport = true;});
  };

  # Without it, SVGs loaded from GTK CSS silently don't render.
  programs.gdk-pixbuf.modulePackages = [pkgs.librsvg];

  # Mount USB drives without root (Dolphin / GTK file dialogs).
  services.udisks2.enable = true;
  services.gvfs.enable = true;

  # brightnessctl's udev rules let the video group change the backlight.
  services.udev.packages = [pkgs.brightnessctl];

  # "kde" makes Qt apps read ~/.config/kdeglobals (written by hypr/scripts/theme-apply.sh).
  qt = {
    enable = true;
    platformTheme = "kde";
    style = "breeze";
  };

  # Electron apps: native Wayland instead of XWayland.
  environment.sessionVariables.NIXOS_OZONE_WL = "1";

  # WiFi changes without a polkit prompt; backlight without sudo.
  users.users.${vars.username}.extraGroups = ["networkmanager" "video"];

  hardware.bluetooth.enable = true;
  hardware.bluetooth.powerOnBoot = true;
  services.blueman.enable = true;
  # Solaar (MX Master buttons, gestures, battery) plus its hidraw udev rules.
  hardware.logitech.wireless = {
    enable = true;
    enableGraphical = true;
  };

  # programs.hyprland enables polkit but no auth agent; without one, GUI
  # admin actions fail silently. hyprland.lua starts this user unit.
  systemd.packages = [pkgs.hyprpolkitagent];

  services.upower.enable = true;
  # Performance / balanced / power saver, switched from the bar or powerprofilesctl.
  services.power-profiles-daemon.enable = true;

  security.rtkit.enable = true;
  services.pulseaudio.enable = false; # conflicts with PipeWire's pulse emulation
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
    wireplumber.enable = true;
    # Without a2dp_sink/hfp_hf, headphones that also advertise Audio Source
    # (Rêve gris) can't connect as a phone-style source with no output.
    # Cost: no streaming from a phone to this machine.
    wireplumber.extraConfig."51-bluez-roles"."monitor.bluez.properties"."bluez5.roles" = [
      "a2dp_source"
      "bap_source"
      "bap_sink"
      "hfp_ag"
    ];
    # No AAC: Rêve gris connects with it but plays silence; SBC works.
    wireplumber.extraConfig."52-bluez-codecs"."monitor.bluez.properties"."bluez5.codecs" = [
      "sbc"
      "sbc_xq"
      "ldac"
      "aptx"
      "aptx_hd"
      "lc3"
      "msbc"
      "cvsd"
    ];
  };

  environment.systemPackages = with pkgs; [
    kitty
    kdePackages.ocean-sound-theme # event sounds (quickshell/Sound.qml)
    rofi
    quickshell # the bar: dotfiles/quickshell, started by hypr/scripts/bar.sh
    cava
    nwg-look

    hyprpaper
    swaybg # fallback when hyprpaper can't start, see hypr/scripts/wallpaper.sh
    hypridle
    hyprpolkitagent
    libnotify
    grim
    slurp
    wl-clipboard
    cliphist
    libqalculate # qalc: unit and currency conversion in the bar's search (Super+R)
    satty # annotation in the screenshot studio (quickshell/Studio.qml)
    wayscriber # drawing over the screen (Super+X)
    hyprpicker # the colour picker (quickshell/Colors.qml)
    wf-recorder # screen recording in the studio
    pavucontrol
    networkmanagerapplet
    brightnessctl
    (catppuccin-sddm.override {
      flavor = "mocha";
      accent = "mauve";
      font = "JetBrainsMono Nerd Font";
      fontSize = "11";
    })
    playerctl
    kdePackages.dolphin
    kdePackages.breeze-icons
    kdePackages.kio # no longer pulled in by Dolphin since nixos-25.11
    kdePackages.kio-fuse
    kdePackages.kio-extras # sftp:// etc. in Dolphin
    nerd-fonts.jetbrains-mono
    font-awesome

    firefox
    obsidian
    # Spicetify-patched; theme-apply.sh writes the colours (nixOS/spotify).
    (callPackage ../spotify/package.nix {
      colorsPath = "/home/${vars.username}/.local/state/spotify-theme/colors.css";
    })
    neovim
    kdePackages.gwenview
    tev # HDR/EXR: exposure, layers and channels, which Gwenview lacks
    mpv
    zathura # PDF/EPUB/DjVu; colours from dotfiles/zathura/palette.tmpl
    hoppscotch
    filezilla
    # The default build has no CUDA kernels: Cycles silently renders on the CPU.
    (
      if vars.nvidiaEnable
      then blender.override {cudaSupport = true;}
      else blender
    )
    # Vencord loads ~/.config/Vencord/settings/quickCss.css, which
    # theme-apply.sh renders from the current palette. Discord's web client
    # updates itself, and an older Vencord breaks it (blank window): bump this
    # pin when that happens.
    (discord.override {
      withVencord = true;
      # Since 1.15.20 upstream uses pnpm 12 and a catalog for @types/react,
      # so nixpkgs' lockfile patch no longer applies (nor is needed).
      vencord = vencord.overrideAttrs (final: prev: {
        version = "1.15.21";
        src = fetchFromGitHub {
          owner = "Vendicated";
          repo = "Vencord";
          tag = "v${final.version}";
          hash = "sha256-VQby2QDQ7qu3d0AbOzq1APieWyZhawLNeHfuxYJrAMc=";
        };
        patches = [];
        postPatch = "";
        nativeBuildInputs = map (p:
          if p == pnpm_11
          then pnpm_12
          else p)
        prev.nativeBuildInputs;
        pnpmDeps = fetchPnpmDeps {
          inherit (final) pname src;
          pnpm = pnpm_12;
          fetcherVersion = 4;
          hash = "sha256-3b45LAJfknpWMItWOVnLRaFA3mfI4hk0sZ27h2QqlhI=";
        };
      });
    })
  ];
}
