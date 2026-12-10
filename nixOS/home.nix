{
  config,
  pkgs,
  lib,
  vars,
  ...
}: let
  # Guarded so a shell reading several of these files adds it only once.
  localBinPath = ''case ":$PATH:" in *":$HOME/.local/bin:"*) ;; *) export PATH="$HOME/.local/bin:$PATH" ;; esac'';
in {
  home.username = vars.username;
  home.homeDirectory = "/home/${vars.username}";
  home.stateVersion = "24.11";

  # Doom manages itself (git clone + doom sync) rather than being nixified.
  programs.emacs = {
    enable = true;
    package = pkgs.emacs-pgtk;
  };

  # Socket-activated daemon. Needs `loginctl enable-linger` to outlive the session.
  services.emacs = {
    enable = true;
    client.enable = true;
    defaultEditor = true;
    socketActivation.enable = true;
  };

  # Tools Doom expects on PATH.
  home.packages = with pkgs; [
    git
    ripgrep
    fd
    coreutils
    imagemagick
    sqlite # org-roam
    fontconfig
    nerd-fonts.jetbrains-mono
    gnutls
    unzip
    python3 # herdr's Claude Code hook runs under python3
  ];

  home.activation.installDoomEmacs = lib.hm.dag.entryAfter ["writeBoundary"] ''
    DOOM_DIR="$HOME/.config/emacs"
    DOOM_CONF="$HOME/.config/doom"

    if [ ! -d "$DOOM_DIR" ]; then
      $DRY_RUN_CMD ${pkgs.git}/bin/git clone --depth 1 \
        https://github.com/doomemacs/doomemacs "$DOOM_DIR"
    fi

    if [ ! -d "$DOOM_CONF" ]; then
      $DRY_RUN_CMD "$DOOM_DIR/bin/doom" install --no-env -! \
        || echo "doom install failed - run 'doom install' manually as the ${vars.username} user"
    fi
  '';

  home.sessionPath = ["$HOME/.config/emacs/bin" "$HOME/.local/bin"];

  # The shell greeting. ANSI colours, so it follows the theme like the prompt.
  programs.fastfetch = {
    enable = true;
    settings = {
      logo = {
        source = "nixos";
        padding = {
          top = 1;
          left = 2;
          right = 3;
        };
        color = {
          "1" = "blue";
          "2" = "cyan";
        };
      };
      display = {
        separator = "  ";
        key.width = 13;
        color = {
          keys = "magenta";
          title = "blue";
        };
      };
      modules = [
        {
          type = "title";
          format = "{user-name-colored}@{host-name-colored}";
        }
        "break"
        {
          type = "os";
          key = "  OS";
        }
        {
          type = "host";
          key = "󰌢  Host";
        }
        {
          type = "kernel";
          key = "  Kernel";
        }
        {
          type = "uptime";
          key = "󰅐  Uptime";
        }
        {
          type = "packages";
          key = "󰏖  Packages";
        }
        {
          type = "shell";
          key = "  Shell";
        }
        {
          type = "wm";
          key = "  WM";
        }
        {
          type = "terminal";
          key = "  Terminal";
        }
        {
          type = "cpu";
          key = "  CPU";
        }
        {
          type = "gpu";
          key = "󰢮  GPU";
        }
        {
          type = "memory";
          key = "  Memory";
        }
        {
          type = "disk";
          key = "󰋊  Disk";
          folders = "/";
        }
        {
          type = "localip";
          key = "󰩟  Local IP";
        }
        "break"
        {
          type = "colors";
          symbol = "circle";
        }
      ];
    };
  };

  # Hermes Agent's installer (and similar ones) append this line to .bashrc,
  # .profile and .bash_profile unless they already set PATH with .local/bin;
  # home-manager's copies are read-only, so the append fails the install.
  # sessionPath already covers PATH; the line is mainly that marker.
  home.file.".bash_profile".source = lib.mkForce (pkgs.writeText "bash_profile" ''
    # include .profile if it exists
    [[ -f ~/.profile ]] && . ~/.profile

    # include .bashrc if it exists
    [[ -f ~/.bashrc ]] && . ~/.bashrc

    ${localBinPath}
  '');

  programs.bash = {
    enable = true;
    historySize = 50000;
    historyFileSize = 100000;
    historyControl = ["ignoreboth" "erasedups"];
    shellOptions = ["histappend" "checkwinsize" "globstar" "autocd" "cdspell"];

    # Non-login shells (herdr panes, terminal tabs) only read .bashrc, so load
    # home.sessionPath / sessionVariables here too. The script guards against double-sourcing.
    bashrcExtra = ''
      . "${config.home.profileDirectory}/etc/profile.d/hm-session-vars.sh"
      ${localBinPath}
    '';

    profileExtra = localBinPath;

    initExtra = ''
      # Interactive shells only, so scp/rsync/git-over-ssh stay clean.
      if [[ $- == *i* ]]; then
        fastfetch
      fi

      # move/copy/rename --source <path> --destination <path>
      _parse_source_dest() {
        local fn_name="$1"; shift
        __src=""
        __dst=""
        while [[ $# -gt 0 ]]; do
          case "$1" in
            --source) __src="$2"; shift 2 ;;
            --destination) __dst="$2"; shift 2 ;;
            *) echo "Unknown option: $1" >&2; return 1 ;;
          esac
        done
        if [[ -z "$__src" || -z "$__dst" ]]; then
          echo "Usage: $fn_name --source <path> --destination <path>" >&2
          return 1
        fi
      }

      move() {
        _parse_source_dest move "$@" || return 1
        mv -- "$__src" "$__dst"
      }

      copy() {
        _parse_source_dest copy "$@" || return 1
        cp -r -- "$__src" "$__dst"
      }

      rename() {
        _parse_source_dest rename "$@" || return 1
        mv -- "$__src" "$__dst"
      }

      # No args: terminal Emacs. Otherwise: the Doom CLI.
      doom() {
        if [ $# -eq 0 ]; then
          emacs -nw
        else
          "$HOME/.config/emacs/bin/doom" "$@"
        fi
      }

      # nixos-rebuild picks the host from the hostname.
      alias rebuild='sudo nixos-rebuild switch --flake /etc/nixos'

      # Pull, install into /etc/nixos, rebuild, post-install.
      update-server() {
        local repo="$HOME/dotFiles"
        if [ ! -d "$repo" ]; then
          echo "Repo not found at $repo — edit the 'update-server' function in home.nix if it lives elsewhere." >&2
          return 1
        fi
        (
          set -e
          cd "$repo"
          git pull
          ./scripts/install.sh
          sudo nixos-rebuild switch --flake /etc/nixos
          ./scripts/post-install.sh
        )
      }

      # backup/restore --nixVars: copy vars.nix to/from ~/backup.
      backup() {
        case "$1" in
          --nixVars)
            mkdir -p "$HOME/backup"
            if [ ! -f "$HOME/dotFiles/nixOS/vars.nix" ]; then
              echo "Not found: $HOME/dotFiles/nixOS/vars.nix" >&2
              return 1
            fi
            cp "$HOME/dotFiles/nixOS/vars.nix" "$HOME/backup/vars.nix" \
              && echo "Backed up vars.nix -> $HOME/backup/vars.nix"
            ;;
          *)
            echo "Usage: backup --nixVars" >&2
            return 1
            ;;
        esac
      }

      restore() {
        case "$1" in
          --nixVars)
            if [ ! -f "$HOME/backup/vars.nix" ]; then
              echo "No backup found at $HOME/backup/vars.nix — run 'backup --nixVars' first" >&2
              return 1
            fi
            cp "$HOME/backup/vars.nix" "$HOME/dotFiles/nixOS/vars.nix" \
              && echo "Restored vars.nix -> $HOME/dotFiles/nixOS/vars.nix"
            ;;
          *)
            echo "Usage: restore --nixVars" >&2
            return 1
            ;;
        esac
      }
    '';
  };

  # Terminal: every colour below is an ANSI name, so it comes from kitty's
  # palette and follows theme-apply.sh (and the local theme over SSH).
  programs.starship = {
    enable = true;
    settings = {
      add_newline = true;
      format = "[╭─](bright-black)$username$hostname$os$directory$git_branch$git_state$git_status$nix_shell$python$nodejs$rust$cmd_duration$line_break[╰─](bright-black)$character";
      os = {
        disabled = false;
        style = "bold blue";
        format = "[$symbol]($style)";
        symbols.NixOS = " ";
      };
      username = {
        style_user = "bold green";
        format = "[$user]($style)@";
      };
      hostname = {
        style = "bold green";
        ssh_symbol = " ";
        format = "[$ssh_symbol$hostname]($style) ";
      };
      directory = {
        style = "bold blue";
        truncation_length = 3;
        truncation_symbol = "…/";
        read_only = " 󰌾";
        format = "[$path]($style)[$read_only]($read_only_style) ";
      };
      git_branch = {
        symbol = " ";
        style = "bold purple";
        format = "[$symbol$branch]($style) ";
      };
      git_status = {
        style = "yellow";
        format = "([$all_status$ahead_behind]($style) )";
      };
      nix_shell = {
        symbol = " ";
        style = "cyan";
        format = "[$symbol$state]($style) ";
      };
      python.format = "[$symbol$virtualenv]($style) ";
      nodejs.format = "[$symbol$version]($style) ";
      rust.format = "[$symbol$version]($style) ";
      cmd_duration = {
        min_time = 2000;
        style = "bright-black";
        format = "[󱦟 $duration]($style) ";
      };
      character = {
        success_symbol = "[❯](bold purple)";
        error_symbol = "[❯](bold red)";
      };
    };
  };

  # ls, ll, la, lt, lla
  programs.eza = {
    enable = true;
    icons = "auto";
    git = true;
    extraOptions = ["--group-directories-first"];
  };

  programs.bat = {
    enable = true;
    config = {
      theme = "ansi";
      style = "numbers,changes,header";
    };
  };

  programs.fzf = {
    enable = true;
    defaultOptions = ["--height=40%" "--layout=reverse" "--border=rounded" "--prompt=❯ " "--pointer=▌" "--marker=+"];
    colors = {
      fg = "-1";
      bg = "-1";
      hl = "magenta";
      "fg+" = "-1";
      "bg+" = "0";
      "hl+" = "magenta";
      info = "cyan";
      prompt = "blue";
      pointer = "magenta";
      marker = "green";
      spinner = "cyan";
      header = "blue";
      border = "8";
    };
  };

  # z <part of a path>, zi to pick with fzf.
  programs.zoxide.enable = true;

  programs.git = {
    enable = true;
    settings.user = {
      name = vars.username;
      email = vars.gitEmail;
    };
    # Remembers HTTP logins (Forgejo on mnemosyne) after the first push:
    # saved in plain text in ~/.git-credentials (mode 600). Use a Forgejo
    # access token as the password, not the account password.
    settings.credential.helper = "store";
  };
}
