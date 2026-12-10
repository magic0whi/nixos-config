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
  stateDir = config.xdg.stateHome + "/cli-proxy-api";

  mk_activation_script =
    name: so_path:
    lib.hm.dag.entryAfter [ "linkGeneration" ] ''
      run mkdir -p "${stateDir}/plugins"
      run rm -f "${stateDir}/plugins/${name}"*.so
      run rm -f "${stateDir}/plugins/"*/*/${name}*.so
      run install -m755 ${so_path} "${stateDir}/plugins/${name}.so"
    '';

  # Upstream installs the shared library under a Go OS/arch-specific subdir.
  cpa-reductant-plugin =
    let
      inherit (pkgs.stdenv) hostPlatform;
    in
    "${pkgs.cpa-reductant}/lib/cliproxyapi/plugins"
    + "/${hostPlatform.go.GOOS}/${hostPlatform.go.GOARCH}"
    + "/cpa-reductant${hostPlatform.extensions.sharedLibrary}";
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
              model.enabled = true;
            };
            opencode-go-oauth.enabled = true;
          };
        };
        management.secret-key = config.sops.placeholder.cpa_management_password;
      };
    };

    # CPA only loads regular files from its plugin dir and silently skips
    # symlinks, so copy the shared library instead of linking it. Both
    # plugins provide the `commandcode` provider, so drop every copy of the
    # old bridge and any store-installed copy before installing this one.
    home.activation.cpa-commandcode-studio-plugin = mk_activation_script "commandcode-studio" (
      mypkg.cpa-commandcode-studio + "/lib/commandcode-studio.so"
    );

    # The release was installed by hand first; replace it with the store copy.
    # Keep the plain filename so CPA derives the `gemini-web2api` plugin ID.
    home.activation.cpa-gemini-web2api-plugin = mk_activation_script "gemini-web2api" (
      mypkg.cpa-gemini-web2api + "/lib/gemini-web2api.so"
    );

    home.activation.cpa-reductant-plugin = mk_activation_script "cpa-reductant" cpa-reductant-plugin;

    home.activation.cpa-opencode-go-oauth-plugin = mk_activation_script "opencode-go-oauth" (
      mypkg.cpa-opencode-go-oauth + "/lib/opencode-go-oauth.so"
    );
  };
}
