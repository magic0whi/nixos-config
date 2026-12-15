{
  mySecrets,
  config,
  const,
  mylib,
  xdgRel,
  ...
}:
{
  home.persistence."/persistent".directories = [
    "${xdgRel.cacheHome}/nix" # Flake input caches
    "${xdgRel.dataHome}/nix" # Accepted flake `nixConfig` (trusted-settings.json) and REPL history
  ];

  xdg.configFile."nix/public.key".text = const.nixCache.publicKey;
  sops = {
    secrets =
      let
        sopsFile = mySecrets.services."niks3_shared.sops.yaml";
      in
      {
        github_token.sopsFile = mySecrets.services."github.sops.yaml";
        "nix_secret.key" = {
          sopsFile = mySecrets."nix_secret.key.sops";
          format = "binary";
          path = "${config.xdg.configHome}/nix/secret.key";
        };
        niks3_cache_access_key = { inherit sopsFile; };
        niks3_cache_secret_key = { inherit sopsFile; };
      };
    templates = {
      aws_credentials = {
        path = "${config.home.homeDirectory}/.aws/credentials";
        content = mylib.toINI {
          nixbuilder = {
            aws_access_key_id = config.sops.placeholder.niks3_cache_access_key;
            aws_secret_access_key = config.sops.placeholder.niks3_cache_secret_key;
          };
        };
      };
      "nix-access-tokens.conf".content = mylib.toConf {
        access-tokens = "github.com=${config.sops.placeholder.github_token}";
      };
    };
  };
  nix.extraOptions = ''
    !include ${config.sops.templates."nix-access-tokens.conf".path}
  '';
}
