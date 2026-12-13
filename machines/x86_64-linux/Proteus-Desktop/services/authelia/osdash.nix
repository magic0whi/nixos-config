{ lib, const, ... }:
{
  services.authelia.instances.main.settings.identity_providers.oidc = {
    claims_policies = {
      # https://www.authelia.com/integration/openid-connect/openid-connect-1.0-claims/#restore-functionality-prior-to-claims-parameter
      opensearch_policy.id_token = [
        "preferred_username"
        "name"
        "email"
        "groups"
      ];
    };
    clients = lib.singleton {
      client_id = "osdash";
      client_name = "OpenSearch Dashboards";
      client_secret = const.hashes.authelia.oidc.osdash;
      redirect_uris = [ "https://osdash.${const.domain}/auth/openid/login" ];
      scopes = [
        "openid"
        "profile"
        "email"
        "groups"
      ];
      token_endpoint_auth_method = "client_secret_post";
      claims_policy = "opensearch_policy"; # https://github.com/opensearch-project/security/issues/2040
    };
  };
}
