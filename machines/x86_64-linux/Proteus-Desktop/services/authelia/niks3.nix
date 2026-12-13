{ lib, const, ... }:
{
  services.authelia.instances.main.settings.identity_providers.oidc.clients = lib.singleton {
    client_id = "niks3";
    client_name = "Niks3 Client Credentials";
    client_secret = const.hashes.authelia.oidc.niks3;
    grant_types = [ "client_credentials" ];
    scopes = [ "authelia.bearer.authz" ];
    # Niks3 requires a signed JWT, force Authelia to issue a signed JWT access token instead of access token only
    access_token_signed_response_alg = "RS256";
    audience = [ "niks3" ]; # Whitelist the requested audience
    token_endpoint_auth_method = "client_secret_basic";
  };
}
