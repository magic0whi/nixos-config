{ lib, const, ... }:
{
  services.authelia.instances.main.settings.identity_providers.oidc.clients = lib.singleton {
    client_id = "grafana";
    client_name = "Grafana";
    client_secret = const.hashes.authelia.oidc.grafana;
    require_pkce = true;
    pkce_challenge_method = "S256";
    redirect_uris = [ "https://grafana.${const.domain}/login/generic_oauth" ];
    scopes = [
      "openid"
      "profile"
      "groups"
      "email"
    ];
  };
}
