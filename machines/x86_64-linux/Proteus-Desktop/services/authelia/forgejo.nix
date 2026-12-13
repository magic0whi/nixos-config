{ lib, const, ... }:
{
  services.authelia.instances.main.settings.identity_providers.oidc.clients = lib.singleton {
    client_id = "forgejo";
    client_name = "Forgejo";
    client_secret = const.hashes.authelia.oidc.forgejo;
    redirect_uris = [ "https://git.${const.domain}/user/oauth2/Authelia/callback" ];
    require_pkce = true;
    pkce_challenge_method = "S256"; # effectively enables the require_pkce
  };
}
