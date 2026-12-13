{ lib, const, ... }:
{
  services.authelia.instances.main.settings.identity_providers.oidc.clients = lib.singleton {
    client_id = "papra";
    client_name = "Papra";
    client_secret = const.hashes.authelia.oidc.papra;
    redirect_uris = [ "https://papra.${const.domain}/api/auth/oauth2/callback/authelia" ];
    # authorization_policy = "one_factor";
    token_endpoint_auth_method = "client_secret_post";
  };
}
