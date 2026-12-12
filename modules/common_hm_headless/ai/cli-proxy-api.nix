{
  config,
  const,
  lib,
  mypkg,
  mySecrets,
  pkgs,
  ...
}:
{
  sops.secrets =
    let
      sopsFile = mySecrets + "/services/cli-proxy-api.sops.yaml";
    in
    lib.mkIf config.services.cliProxyAPI.enable {
      cpa_nvidia_token = { inherit sopsFile; };
      cpa_amd_token = { inherit sopsFile; };
    };

  services.cliProxyAPI = {
    settings.api-keys.openai-compatibility = [
      {
        priority = 10;
        name = "NVIDIA NIM";
        base-url = "https://integrate.api.nvidia.com/v1";
        keys = [ { api-key = config.sops.placeholder.cpa_nvidia_token; } ];
        models = [
          { name = "minimaxai/minimax-m3.1-flash"; }
          { name = "moonshotai/kimi-k3.1-pro"; }
          { name = "thinkingmachines/inkling-2-small"; }
          { name = "z-ai/glm-5.3-flash"; }
        ];
      }
      {
        priority = 10;
        name = "AMD AI";
        base-url = "https://developer.amd.com.cn/radeon/api/v1";
        keys = [ { api-key = config.sops.placeholder.cpa_amd_token; } ];
        models = [
          {
            name = "DeepSeek-V4.1-Flash";
            alias = "deepseek/deepseek-v4.1-flash";
          }
          { name = "GLM-5.3-Flash"; }
          { name = "MiMo-V2.6-Flash"; }
          { name = "Qwen4-35B-A3B"; }
        ];
      }
    ];

    plugins = {
      commandcode-studio.source = mypkg.cpa-commandcode-studio + "/lib/commandcode-studio.so";
      # Keep the plain filename so CPA derives the `gemini-web2api` plugin ID.
      gemini-web2api = {
        source = mypkg.cpa-gemini-web2api + "/lib/gemini-web2api.so";
        # Keep the plugin state inside the already-persisted CLIProxyAPI
        # directory; its account credentials are still synced to
        # `~/.cli-proxy-api/gemini-web2api-*.json`.
        config.data_dir = "${config.services.cliProxyAPI.stateDir}/gemini-web2api";
      };
      cpa-reductant = {
        # Upstream installs the shared library under a Go OS/arch-specific subdir.
        source =
          let
            inherit (pkgs.stdenv) hostPlatform;
          in
          "${pkgs.cpa-reductant}/lib/cliproxyapi/plugins/${hostPlatform.go.GOOS}/${hostPlatform.go.GOARCH}"
          + "/cpa-reductant${hostPlatform.extensions.sharedLibrary}";
        config = {
          # Whitelist
          allow = builtins.attrValues const.browserExts.firefox ++ [
            # Name
            const.userFullName

            # Email
            const.email

            # Keywords
            "KeePassXC"
            "HappyEyeballsV3"
          ];
          model.enabled = true;
        };
      };
    };
  };
}
