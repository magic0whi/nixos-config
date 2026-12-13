{ pkgs, ... }:
{
  services.magpie = {
    enable = true;
    systemd.enable = !pkgs.stdenv.hostPlatform.isDarwin;
    launchd.enable = pkgs.stdenv.hostPlatform.isDarwin;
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
      redactWordsAnyCase = true; # Case insensitive
      redactWords = [
        "magpie"
        "cliproxyapi"
        "cli-proxy-api"
        "HappyEyeballsV3"
      ];
      tray = "window";
    };
    plugins = [
      "@magpie-community/opencode-agy-tui-auth@latest"
      "@magpie-community/opencode-cloudflare-workers-ai-auth@latest"
      "@magpie-community/opencode-commandcode-auth@latest"
      "magpie-amd-cloud@latest"
    ];
  };
}
