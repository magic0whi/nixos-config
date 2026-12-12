{
  services.magpie = {
    enable = true;
    systemd.enable = true;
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
      "@magpie-community/opencode-commandcode-auth@latest"
      "@magpie-community/opencode-cloudflare-workers-ai-auth@latest"
    ];
  };
}
