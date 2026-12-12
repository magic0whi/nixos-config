{
  pkgs,
  lib,
  mylib,
  config,
  mySecrets,
  xdgRel,
  ...
}:
let
  cfg = config.services.cliProxyAPI;
  yamlFormat = pkgs.formats.yaml { };

  mk_activation_script =
    name: so_path:
    lib.hm.dag.entryBetween [ "reloadSystemd" ] [ "linkGeneration" ] ''
      run mkdir -p "${cfg.stateDir}/plugins"
      run rm -f "${cfg.stateDir}/plugins/${name}"*.so
      run rm -f "${cfg.stateDir}/plugins/"*/*/${name}*.so
      run install -m755 ${so_path} "${cfg.stateDir}/plugins/${name}.so"
    '';
in
{
  options.services.cliProxyAPI = {
    enable = lib.mkEnableOption "the CLIProxyAPI gateway";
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
    stateDir = lib.mkOption {
      readOnly = true;
      type = lib.types.str;
      default = config.xdg.stateHome + "/cli-proxy-api";
      description = "Where OAuth credentials and plugins are stored.";
    };
    settings = lib.mkOption {
      inherit (yamlFormat) type;
      default = { };
      description = "Extra `config.yaml` content, merged over the base config.";
    };
    plugins = lib.mkOption {
      default = { };
      description = "Plugins by ID. Each shared library is installed into the plugin directory and enabled.";
      type = lib.types.attrsOf (
        lib.types.submodule {
          options = {
            source = lib.mkOption {
              type = lib.types.str;
              description = "Shared library to install; its file name is the plugin ID.";
            };
            config = lib.mkOption {
              inherit (yamlFormat) type;
              default = { };
              description = "Plugin config, beside `enabled = true`.";
            };
          };
        }
      );
    };
  };

  config = lib.mkIf cfg.enable {
    home = {
      persistence."/persistent".directories = [
        "${xdgRel.configHome}/cli-proxy-api"
        "${xdgRel.stateHome}/cli-proxy-api"
        ".cli-proxy-api"
      ];
      packages = [ pkgs.llm-agents.cli-proxy-api ];

      # NOTE: CPA only loads regular files from its plugin dir and silently skips
      # symlinks, so copy the shared library instead of linking it.
      activation = lib.mapAttrs' (
        name: p: lib.nameValuePair "cpa-plug-${name}" (mk_activation_script name p.source)
      ) cfg.plugins;
    };

    sops.secrets =
      let
        sopsFile = mySecrets + "/services/cli-proxy-api.sops.yaml";
      in
      {
        cpa_token = { inherit sopsFile; };
        cpa_management_password = { inherit sopsFile; };
      };

    # https://github.com/router-for-me/CLIProxyAPI/blob/v8.1.18/config.example.yaml
    services.cliProxyAPI.settings = {
      config-version = 8;
      server = {
        inherit (cfg) host port;
        server-id = "c985d80e-a775-4ce4-8aef-ac3c1aa3d9ee";
      };
      oauth.auth-dir = cfg.stateDir; # where OAuth credentials are stored
      access.api-keys = [ config.sops.placeholder.cpa_token ];
      management.secret-key = config.sops.placeholder.cpa_management_password;
      plugins = {
        enabled = true;
        dir = "${cfg.stateDir}/plugins";
        configs = lib.mapAttrs (_: p: { enabled = true; } // p.config) cfg.plugins;
      };
    };

    sops.templates."cli-proxy-api-config.yaml" = {
      path = "${config.xdg.configHome}/cli-proxy-api/config.yaml";
      content = mylib.toYAML cfg.settings;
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
        ]
        ++ lib.mapAttrsToList (_: p: p.source) cfg.plugins;
      };
      Service.ExecStart = "${lib.getExe pkgs.llm-agents.cli-proxy-api} --config ${
        config.sops.templates."cli-proxy-api-config.yaml".path
      }";
      Install.WantedBy = [ "default.target" ];
    };
  };
}
