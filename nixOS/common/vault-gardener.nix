# vault-gardener (vaultGardenerEnable): keeps the Obsidian vault tidy and edits it
# on request, every change approved first, on Telegram or on its web page. install.sh clones the repo
# (athena's projectRepos) into projectsDir; this runs it from there with the system
# Python (it has no dependencies beyond the standard library) and git.
#
# - vault-gardener-bot: the Telegram bot and the web page on :3010 (tailnet only),
#   always on. The page's Settings write ~/.config/vault-gardener/overrides.toml on
#   top of the generated config.
# - vault-gardener-run (+ timer): the scheduled pass, recap sent on Telegram.
#
# Settings are generated into /etc/vault-gardener/config.toml. The two secrets stay
# out of the repo and the Nix store, in files you create once (see doc/hosts.md):
#   ~/.config/vault-gardener/telegram.env    TELEGRAM_BOT_TOKEN=…, TELEGRAM_CHAT_ID=…
#   ~/.config/vault-gardener/git-credentials http://<user>:<token>@mnemosyne:3000
# Both units wait (ConditionPathExists) until the repo and those files exist.
{
  config,
  lib,
  pkgs,
  vars,
  ...
}: let
  enable = vars.vaultGardenerEnable or false;
  repo = "${vars.projectsDir}/vault-gardener";
  home = config.users.users.${vars.username}.home;
  secrets = "${home}/.config/vault-gardener";
  python = pkgs.python3;
  configFile = pkgs.writeText "vault-gardener-config.toml" ''
    [vault]
    source = "${vars.vaultGardenerSource or "http://mnemosyne:3000/${vars.username}/Vault"}"
    workdir = "${home}/.cache/vault-gardener/vault"
    branch = "master"
    home = "Home"

    [run]
    expiry_days = 7
    push = true
    state_file = "${home}/.local/state/vault-gardener/state.json"

    [telegram]
    env_file = "${secrets}/telegram.env"

    [clip]
    ytdlp_url = "${vars.vaultGardenerYtdlpUrl or ""}"

    [model]
    url = "http://127.0.0.1:11434"
    name = "${vars.vaultGardenerModel or "qwen3:14b"}"
    context = 16384
    timeout = 300
  '';
  common = {
    User = vars.username;
    WorkingDirectory = repo;
    Environment = [
      "HOME=${home}"
      "PYTHONUNBUFFERED=1"
      "VAULT_GARDENER_CONFIG=/etc/vault-gardener/config.toml"
      # Pushes authenticate with the token in git-credentials, nothing else.
      "GIT_CONFIG_COUNT=1"
      "GIT_CONFIG_KEY_0=credential.helper"
      # Quoted: systemd splits Environment= values at spaces, which would leave just
      # "store" (the default ~/.git-credentials) and make every push ask for a login.
      ''"GIT_CONFIG_VALUE_0=store --file ${secrets}/git-credentials"''
      "GIT_TERMINAL_PROMPT=0"
    ];
  };
  ready = ["${repo}/vault_gardener" "${secrets}/telegram.env" "${secrets}/git-credentials"];
in
  lib.mkIf enable {
    environment.etc."vault-gardener/config.toml".source = configFile;

    systemd.services.vault-gardener-bot = {
      description = "vault-gardener: Telegram bot and web page";
      after = ["network-online.target" "ollama.service"];
      wants = ["network-online.target"];
      wantedBy = ["multi-user.target"];
      restartTriggers = [configFile];
      path = [pkgs.git];
      unitConfig.ConditionPathExists = ready;
      serviceConfig =
        common
        // {
          ExecStart = "${python}/bin/python3 -m vault_gardener bot";
          Restart = "always";
          RestartSec = 10;
        };
    };

    systemd.services.vault-gardener-run = {
      description = "vault-gardener scheduled run";
      after = ["network-online.target" "ollama.service"];
      wants = ["network-online.target"];
      path = [pkgs.git];
      unitConfig.ConditionPathExists = ready;
      serviceConfig =
        common
        // {
          Type = "oneshot";
          ExecStart = "${python}/bin/python3 -m vault_gardener run";
          # A first full retag asks the model about every note.
          TimeoutStartSec = "2h";
        };
    };

    systemd.timers.vault-gardener-run = {
      description = "vault-gardener weekly run";
      wantedBy = ["timers.target"];
      timerConfig = {
        OnCalendar = vars.vaultGardenerSchedule or "Mon *-*-* 07:00:00";
        # A run missed while athena was off starts at the next boot.
        Persistent = true;
      };
    };
  }
