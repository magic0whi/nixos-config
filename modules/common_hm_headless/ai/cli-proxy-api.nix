{
  pkgs,
  lib,
  mylib,
  mypkg,
  config,
  mySecrets,
  xdgRel,
  ...
}:
let
  cfg = config.services.cliProxyAPI;
  stateDir = config.xdg.stateHome + "/.cli-proxy-api";
in
{
  options.services.cliProxyAPI.enable = lib.mkEnableOption "the CLIProxyAPI gateway" // {
    default = true;
  };

  config = lib.mkIf cfg.enable {
    home = {
      persistence."/persistent".directories = [
        "${xdgRel.configHome}/cli-proxy-api"
        ".cli-proxy-api"
      ];
      packages = [ pkgs.llm-agents.cli-proxy-api ];
    };

    sops.secrets = {
      cpa_token.sopsFile = mySecrets + "/services/cli-proxy-api.sops.yaml";
      cpa_management_password.sopsFile = mySecrets + "/services/cli-proxy-api.sops.yaml";
    };

    sops.templates."cli-proxy-api-config.yaml" = {
      path = "${config.xdg.configHome}/cli-proxy-api/config.yaml";
      content = mylib.toYAML {
        config-version = 8;
        server = {
          host = "127.0.0.1"; # Set "" will binds all interfaces
          port = 8317;
          server-id = "c985d80e-a775-4ce4-8aef-ac3c1aa3d9ee";
        };
        oauth.auth-dir = stateDir; # where OAuth credentials are stored
        access.api-keys = [ config.sops.placeholder.cpa_token ];
        plugins = {
          enabled = true;
          dir = "${stateDir}/plugins";
          configs.commandcode-bridge.enabled = true;
        };
        management.secret-key = config.sops.placeholder.cpa_management_password;
      };
    };

    # CPA only loads regular files from its plugin dir and silently skips
    # symlinks, so copy the shared library instead of linking it.
    home.activation.commandcode-bridge-plugin = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
      run mkdir -p "${stateDir}/plugins"
      run rm -f "${stateDir}/plugins/commandcode-bridge.so"
      run install -m755 ${mypkg.commandcode-bridge}/lib/commandcode-bridge.so "${stateDir}/plugins/commandcode-bridge.so"
    '';
  };
}
