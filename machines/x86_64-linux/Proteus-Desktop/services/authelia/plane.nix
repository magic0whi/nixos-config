{ lib, const, ... }:
{
  services.authelia.instances.main.settings.identity_providers.oidc.clients = lib.singleton {
    client_id = "plane";
    client_name = "Plane";
    client_secret = const.hashes.authelia.oidc.plane;
    redirect_uris = [
      "https://plane.${const.domain}/auth/gitea/callback"
      "https://plane.${const.domain}/auth/gitea/callback/"
    ];
    scopes = [
      "openid"
      "email"
      "profile"
    ];
    token_endpoint_auth_method = "client_secret_post";
  };
}
