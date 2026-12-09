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
          configs.commandcode-studio.enabled = true;
        };
        management.secret-key = config.sops.placeholder.cpa_management_password;
      };
    };

    # CPA only loads regular files from its plugin dir and silently skips
    # symlinks, so copy the shared library instead of linking it. Both
    # plugins provide the `commandcode` provider, so drop every copy of the
    # old bridge and any store-installed copy before installing this one.
    home.activation.commandcode-studio-plugin = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
      run mkdir -p "${stateDir}/plugins"
      run rm -f "${stateDir}/plugins/commandcode-studio"*.so
      run rm -f "${stateDir}/plugins/"*/*/commandcode-studio*.so
      run install -m755 ${mypkg.commandcode-studio}/lib/commandcode-studio.so "${stateDir}/plugins/commandcode-studio-v${mypkg.commandcode-studio.version}.so"
    '';
  };
}
