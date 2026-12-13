{ lib, const, ... }:
{
  services.authelia.instances.main.settings.identity_providers.oidc.clients = lib.singleton {
    client_id = "hass";
    client_name = "Home Assistant";
    client_secret = const.hashes.authelia.oidc.hass;
    require_pkce = true;
    pkce_challenge_method = "S256";
    redirect_uris = [ "https://hass.${const.domain}/auth/oidc/callback" ];
    scopes = [
      "openid"
      "profile"
      "groups"
    ];
    token_endpoint_auth_method = "client_secret_post";
  };
}
