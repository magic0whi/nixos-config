{
  pkgs,
  lib,
  const,
  mylib,
  mypkg,
  config,
  mySecrets,
  xdgRel,
  ...
}:
let
  cfg = config.services.cliProxyAPI;
  stateDir = config.xdg.stateHome + "/cli-proxy-api";

  mk_activation_script =
    name: so_path:
    lib.hm.dag.entryBetween [ "reloadSystemd" ] [ "linkGeneration" ] ''
      run mkdir -p "${stateDir}/plugins"
      run rm -f "${stateDir}/plugins/${name}"*.so
      run rm -f "${stateDir}/plugins/"*/*/${name}*.so
      run install -m755 ${so_path} "${stateDir}/plugins/${name}.so"
    '';
in
{
  options.services.cliProxyAPI = {
    enable = lib.mkEnableOption "the CLIProxyAPI gateway" // {
      default = true;
    };
    host = lib.mkOption {
      type = lib.types.str;
      default = "127.0.0.1";
      description = ''
        Address the gateway binds to. Empty binds all interfaces.
      '';
    };
    port = lib.mkOption {
      type = lib.types.port;
      default = 8317;
      description = "Port the gateway listens on.";
    };
    url = lib.mkOption {
      readOnly = true;
      type = lib.types.str;
      default = "http://${cfg.host}:${toString cfg.port}";
    };
  };

  config = lib.mkIf cfg.enable {
    home = {
      persistence."/persistent".directories = [
        "${xdgRel.configHome}/cli-proxy-api"
        ".cli-proxy-api"
      ];
      packages = [ pkgs.llm-agents.cli-proxy-api ];
    };

    sops.secrets =
      let
        sopsFile = mySecrets + "/services/cli-proxy-api.sops.yaml";
      in
      {
        cpa_token = { inherit sopsFile; };
        cpa_management_password = { inherit sopsFile; };
        cpa_nvidia_token = { inherit sopsFile; };
        cpa_amd_token = { inherit sopsFile; };
      };

    # https://github.com/router-for-me/CLIProxyAPI/blob/v8.1.18/config.example.yaml
    sops.templates."cli-proxy-api-config.yaml" = {
      path = "${config.xdg.configHome}/cli-proxy-api/config.yaml";
      content = mylib.toYAML {
        config-version = 8;
        server = {
          inherit (cfg) host port;
          server-id = "c985d80e-a775-4ce4-8aef-ac3c1aa3d9ee";
        };
        oauth.auth-dir = stateDir; # where OAuth credentials are stored
        access.api-keys = [ config.sops.placeholder.cpa_token ];
        management.secret-key = config.sops.placeholder.cpa_management_password;
        api-keys.openai-compatibility = [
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
          enabled = true;
          dir = "${stateDir}/plugins";
          configs = {
            commandcode-studio.enabled = true;
            # Keep the plugin state inside the already-persisted CLIProxyAPI
            # directory; its account credentials are still synced to
            # `~/.cli-proxy-api/gemini-web2api-*.json`.
            gemini-web2api = {
              enabled = true;
              data_dir = "${stateDir}/gemini-web2api";
            };
            cpa-reductant = {
              enabled = true;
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
    };

    # HM's sops module has no `restartUnits`, so restart via sd-switch when the
    # rendered template changes. Ordering after sops-nix ensures the config
    # exists before the first start.
    systemd.user.services.cli-proxy-api = {
      Unit = {
        Description = "CLIProxyAPI gateway";
        After = [ "sops-nix.service" ];
        # TODO: find other services that should auto restart
        X-Restart-Triggers = [
          config.sops.templates."cli-proxy-api-config.yaml".file
          mypkg.cpa-commandcode-studio
          mypkg.cpa-gemini-web2api
          pkgs.cpa-reductant
        ];
      };
      Service.ExecStart = "${lib.getExe pkgs.llm-agents.cli-proxy-api} --config ${
        config.sops.templates."cli-proxy-api-config.yaml".path
      }";
      Install.WantedBy = [ "default.target" ];
    };

    # NOTE: CPA only loads regular files from its plugin dir and silently skips
    # symlinks, so copy the shared library instead of linking it. Both
    # plugins provide the `commandcode` provider, so drop every copy of the
    # old bridge and any store-installed copy before installing this one.
    home.activation = {
      cpa-plug-commandcode-studio = mk_activation_script "commandcode-studio" (
        mypkg.cpa-commandcode-studio + "/lib/commandcode-studio.so"
      );
      # The release was installed by hand first; replace it with the store copy.
      # Keep the plain filename so CPA derives the `gemini-web2api` plugin ID.
      cpa-plug-gemini-web2api = mk_activation_script "gemini-web2api" (mypkg.cpa-gemini-web2api + "/lib/gemini-web2api.so");
      # Upstream installs the shared library under a Go OS/arch-specific subdir.
      cpa-plug-reductant =
        let
          inherit (pkgs.stdenv) hostPlatform;
        in
        mk_activation_script "cpa-reductant" (
          "${pkgs.cpa-reductant}/lib/cliproxyapi/plugins/${hostPlatform.go.GOOS}/${hostPlatform.go.GOARCH}"
          + "/cpa-reductant${hostPlatform.extensions.sharedLibrary}"
        );
      cpa-plug-opencode-go-oauth = mk_activation_script "opencode-go-oauth" (
        mypkg.cpa-opencode-go-oauth + "/lib/opencode-go-oauth.so"
      );
    };
  };
}
