{ lib, const, ... }:
{
  services.authelia.instances.main.settings.identity_providers.oidc.clients = lib.singleton {
    client_id = "paperless";
    client_name = "Paperless-ngx";
    client_secret = const.hashes.authelia.oidc.paperless;
    redirect_uris = [ "https://paperless.${const.domain}/accounts/oidc/authelia/login/callback/" ];
    scopes = [
      "openid"
      "profile"
      "email"
    ];
    token_endpoint_auth_method = "client_secret_post";
  };
}
