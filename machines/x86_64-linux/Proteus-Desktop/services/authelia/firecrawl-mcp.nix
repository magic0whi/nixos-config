{ const, lib, ... }:
{
  services.authelia.instances.main.settings.identity_providers.oidc = {
    # Ref: https://www.authelia.com/configuration/identity-providers/openid-connect/provider/#custom
    lifespans.custom.firecrawl-mcp.grants.client_credentials.access_token = "24h";
    clients = lib.singleton {
      client_id = "firecrawl-mcp";
      client_name = "Firecrawl MCP";
      client_secret = const.hashes.authelia.oidc.firecrawl-mcp;
      grant_types = [ "client_credentials" ];
      scopes = [ "authelia.bearer.authz" ];
      # The MCP should requests this URL with the RFC 8707 `resource` parameter, not `audience`:
      # Authelia >= 4.39.21 matches audiences exactly (path included), so an
      # origin-only audience can never authorize `/v2/scrape`.
      #
      # Resource matching allows path prefixes, and this entry also whitelists the requested resource.
      audience = [ "https://firecrawl.${const.domain}" ];
      token_endpoint_auth_method = "client_secret_basic";
      lifespan = "firecrawl-mcp";
    };
  };
}
