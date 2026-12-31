{
  config,
  const,
  lib,
  mylib,
  mySecrets,
  pkgs,
  xdgRel,
  ...
}:
{
  # opencode-agy-tui-auth accounts and logins
  home.persistence."/persistent".directories = [ "${xdgRel.stateHome}/agy-tui" ];

  sops = {
    secrets.magpie_web_key.sopsFile = mySecrets.services."magpie.sops.yaml";
    templates."magpie.env".content = mylib.toEnv { MAGPIE_WEB_KEY = config.sops.placeholder.magpie_web_key; };
  };

  # Wait for the secrets: `sops-nix.service` is only wanted by `graphical-session-pre.target` (see const/syncthing.nix)
  systemd.user.services.magpie.Unit = lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
    After = [ "sops-nix.service" ];
    Wants = [ "sops-nix.service" ];
  };

  services.magpie = {
    enable = true;
    systemd.enable = !pkgs.stdenv.hostPlatform.isDarwin;
    launchd.enable = pkgs.stdenv.hostPlatform.isDarwin;
    environmentFiles = [ config.sops.templates."magpie.env".path ];
    mutableSettings = true;
    settings = {
      noAutoDownload = true;
      noAutoUpdate = true;

      noBird = true;
      noStats = true;
      noUpdatePill = true;
      noUsageStats = true;

      redact = true;
      redactPersonal = true; # Mask personal data
      redactRules = [
        {
          kind = "ITIN";
          regex = ''9\d{2}-(?:5\d|6[0-5]|7\d|8[0-8]|9[0-2]|9[4-9])-\d{4}'';
        }
        {
          kind = "CARDS_UNIONPAY";
          regex = ''\b62\d{14,17}\b'';
        }
      ];
      redactAllow = [ "洛天依" ];
      redactModelScore.astrlink-guard = 0.95;
      redactWords = [
        "magpie"
        "cliproxyapi"
        "cli-proxy-api"
        "HappyEyeballsV3"
      ];
      redactWordsAnyCase = true; # Case insensitive

      inherit (const) timeZone; # magpie fallback to GMT in systemd
      tray = "window";
    };
    plugins = [
      "@magpie-community/opencode-agy-tui-auth@latest"
      "@magpie-community/opencode-cloudflare-workers-ai-auth@latest"
      "@magpie-community/opencode-commandcode-auth@latest"
      "@magpie-community/opencode-kiro-auth@latest"
      "chatglm-bridge@latest"
      "magpie-amd-cloud@latest"
    ];
  };
}
