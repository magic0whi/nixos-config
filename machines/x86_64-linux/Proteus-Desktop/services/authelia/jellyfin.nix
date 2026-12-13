{ lib, const, ... }:
{
  services.authelia.instances.main.settings.identity_providers.oidc.clients = lib.singleton {
    client_id = "jellyfin";
    client_name = "Jellyfin";
    client_secret = const.hashes.authelia.oidc.jellyfin;
    require_pkce = true;
    pkce_challenge_method = "S256";
    redirect_uris = [ "https://jellyfin.${const.domain}/sso/OID/redirect/authelia" ];
    scopes = [
      "openid"
      "profile"
      "groups"
    ];
    token_endpoint_auth_method = "client_secret_post";
  };
}
