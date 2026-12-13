{
  mySecrets,
  config,
  lib,
  mylib,
  const,
  ...
}:
let
  hostname = config.networking.hostName;
  hostname_psql = const.networking.findFirstHostBySubdomain "psql";

  restartUnits = map (name: "authelia-${name}.service") (builtins.attrNames config.services.authelia.instances);
in
{
  vars.hostAddrs.${hostname}.easytier.subdomains = {
    A = [ "auth" ];
    AAAA = [ "auth" ];
  };
  sops.secrets =
    let
      sopsFile = mySecrets + "/${hostname}/authelia.sops.yaml";
      owner = config.services.authelia.instances.main.user;
    in
    {
      authelia_jwt_secret = { inherit sopsFile owner restartUnits; };
      authelia_ldap_bind_password = { inherit sopsFile owner restartUnits; };
      authelia_oidc_hmac_secret = { inherit sopsFile owner restartUnits; };
      "authelia_oidc_rsa.pem" = {
        inherit owner restartUnits;
        sopsFile = mySecrets + "/${hostname}/authelia_oidc_rsa.pem.sops";
        format = "binary";
      };
      authelia_session_secret = { inherit sopsFile owner restartUnits; };
      authelia_storage_encryption_key = { inherit sopsFile owner restartUnits; };
    };
  systemd.services =
    let
      clean_units = map (s: lib.removeSuffix ".service" s) restartUnits;
    in
    (lib.genAttrs clean_units (_: {
      serviceConfig.SupplementaryGroups = [ config.services.redis.servers.authelia.group ];
    }));

  services.redis.servers.authelia.enable = true;

  services.authelia.instances.main = {
    enable = true;
    secrets = {
      # To generate those secrets, run
      # nix run nixpkgs#authelia -- crypto rand --length 64 session_secret.txt storage_encryption_key.txt jwt_secret.txt
      jwtSecretFile = config.sops.secrets.authelia_jwt_secret.path;
      oidcHmacSecretFile = config.sops.secrets.authelia_oidc_hmac_secret.path;
      oidcIssuerPrivateKeyFile = config.sops.secrets."authelia_oidc_rsa.pem".path;
      sessionSecretFile = config.sops.secrets.authelia_session_secret.path;
      storageEncryptionKeyFile = config.sops.secrets.authelia_storage_encryption_key.path;
    };
    # LDAP Password Injection. Using `_FILE` suffix tells Authelia to read the contents of the secret path
    environmentVariables = {
      # Render to `settings.authentication_backend.ldap.password`
      AUTHELIA_AUTHENTICATION_BACKEND_LDAP_PASSWORD_FILE = config.sops.secrets.authelia_ldap_bind_password.path;
      # Render to `settings.storage.postgres.password`
      AUTHELIA_STORAGE_POSTGRES_PASSWORD_FILE = config.sops.secrets.authelia_ldap_bind_password.path;
    };
    # https://github.com/authelia/authelia/blob/8a7b642dd78f29c76d126b6f53806472b2a360bd/config.template.yml
    settings =
      let
        base_dn = "dc=" + builtins.replaceStrings [ "." ] [ ",dc=" ] const.domain;
      in
      {
        log.level = "warn"; # Default: info
        theme = "auto";
        default_2fa_method = "totp";
        server = {
          address = "tcp://127.0.0.1:9092"; # Use the new server.address syntax required by the module
          timeouts = {
            read = "120s";
            write = "120s";
          };
          # Ref: https://www.authelia.com/integration/openid-connect/oauth-2.0-bearer-token-usage/#authorization-endpoint-configuration
          endpoints.authz.forward-auth = {
            implementation = "ForwardAuth";
            authn_strategies = [
              {
                name = "HeaderAuthorization";
                # Default: [ Basic ]
                schemes = [
                  "Basic"
                  "Bearer"
                ];
              }
              { name = "CookieSession"; }
            ];
          };
        };
        # Default: https://www.authelia.com/reference/guides/proxy-authorization/#default-endpoints
        # Config Ref: https://www.authelia.com/configuration/miscellaneous/server-endpoints-authz/#schemes
        # endpoints.authz.forward-auth = { };
        session.cookies = [
          {
            # This allows the login cookie to work across all your subdomains
            inherit (const) domain;
            authelia_url = "https://auth.${const.domain}";
            same_site = "lax";
            inactivity = "5 minutes";
            expiration = "1 hour";
            remember_me = "1 month";
          }
        ];
        session.redis.host = config.services.redis.servers.authelia.unixSocket;
        storage.postgres = {
          # Unix socket if psql is on the same machines
          address =
            if hostname == hostname_psql then
              "unix:///run/postgresql/.s.PGSQL.${toString config.services.postgresql.settings.port}"
            else
              "tcp://psql.${const.domain}:${toString config.services.postgresql.settings.port}";
          # tls.minimum_version = "TLS1.3";
          database = config.services.authelia.instances.main.user;
          schema = "public";
          username = config.services.authelia.instances.main.user;
          # Password is injected via environment variable
        };
        notifier.filesystem.filename = "/var/lib/authelia-main/emails.txt"; # TODO use real email
        authentication_backend = {
          ldap = {
            implementation = "custom";
            address = "ldaps://ldap.${const.domain}:636";
            # password = "password"; # Password is injected via environment variable
            timeout = "5s";
            base_dn = base_dn;
            # If have multiple OUs, do not specify additional_users_dn so it searches all OUs under `base_dn`
            # additional_users_dn = "ou=People";
            users_filter = "(&({username_attribute}={input})(objectClass=person))";
            additional_groups_dn = "ou=Group";
            groups_filter = "(member={dn})";
            user = "uid=${config.services.authelia.instances.main.user},ou=ServiceAccounts,${base_dn}";
            attributes = {
              username = "uid";
              display_name = "cn";
              mail = "mail";
              group_name = "cn";
              nickname = "givenName";
              picture = "labeledURI";
              # NOTE: Here the name attribute is used for internal references within Authelia, while the attrset name is
              # the directory server attribute to search
              # Ref: https://www.authelia.com/configuration/first-factor/ldap/#extra
              # extra.homeDirectory ={name = "home_directory"; value_type = "string";};
            };
          };
        };
        access_control = {
          # NOTE: Orders does matter
          rules = [
            {
              policy = "bypass";
              domain = "syncthing.${const.domain}";
              resources = [ "^/rest/noauth/.*$" ];
            }
            {
              policy = "one_factor";
              domain = [
                "prometheus.${const.domain}"
                "*.exporter.${const.domain}"
              ];
              subject = [ [ "user:prometheus" ] ];
            }
            {
              policy = "one_factor";
              domain_regex = ''^admin-api.*\.garage\.${lib.escapeRegex const.domain}$'';
              resources = [ "^/metrics$" ];
            }
            {
              policy = "one_factor";
              domain = "firecrawl.${const.domain}";
              # Ref: https://www.authelia.com/integration/openid-connect/oauth-2.0-bearer-token-usage/#access-control-configuration
              subject = [ [ "oauth2:client:firecrawl-mcp" ] ];
            }
            {
              policy = "one_factor";
              domain = "*.${const.domain}";
              subject = [ [ "group:admins" ] ];
            }
          ];
          default_policy = "deny";
        };
        identity_providers.oidc = {
          cors = {
            endpoints = [
              "authorization"
              "token"
              "revocation"
              "introspection"
              "userinfo"
            ];
          };
          # Map the custom claim policy, ref:
          # https://www.authelia.com/integration/openid-connect/openid-connect-1.0-claims/#custom-claims
          # claims_policies = { };

          # https://www.authelia.com/configuration/identity-providers/openid-connect/clients/
          # TIP: to generate client_secret:
          # `authelia crypto hash generate pbkdf2 --random  --random.charset rfc3986`
          # Ref: https://www.authelia.com/reference/cli/authelia/authelia_crypto_hash_generate_pbkdf2/
          # To verify the PBKDF2 digest, run
          # `nix run nixpkgs#authelia -- crypto hash validate --password "$(systemd-ask-password)" '$pbkdf2-sha512$310000$...'`
          # clients = [ ]; # Splited to standalone nix files
        };
        webauthn = {
          # Ref: https://www.authelia.com/configuration/second-factor/webauthn
          enable_passkey_login = true;
          # let a passkey count as 2FA by itself.
          experimental_enable_passkey_uv_two_factors = true;
        };
      };
  };

  services.traefik = {
    # Allowed IPs to ensure X-Forwarded-* headers (like X-Forwarded-Method) generated by Traefik on other nodes (e.g.,
    # Proteus-Desktop) are preserved and not dropped for security reasons.
    staticConfigOptions.entryPoints.websecure.forwardedHeaders.trustedIPs =
      let
        # Hosts whose Traefik sends forward-auth requests to Authelia
        allowed_hosts = lib.unique (
          builtins.concatMap const.networking.findAllHostContains const.networking.forwardAuthServices
        );
      in
      builtins.concatMap (
        _hostname: with const.networking.allHostAddrs.${_hostname}.easytier; [
          ipv4NoCidr
          ipv6NoCidr
        ]
      ) allowed_hosts;
    dynamicConfigOptions.http =
      let
        authelia_port = toString (mylib.getUriPort config.services.authelia.instances.main.settings.server.address);
      in
      {
        # Authelia's endpoint name correlates with the path of the endpoint, e.g., /api/authz/forward-auth for forward-auth
        # Ref: https://www.authelia.com/configuration/miscellaneous/server-endpoints-authz/#name
        middlewares.authelia-auth.forwardAuth.address = "http://127.0.0.1:${authelia_port}/api/authz/forward-auth?authelia_url=${(builtins.head config.services.authelia.instances.main.settings.session.cookies).authelia_url}/";
        # Router for the login portal
        routers.authelia = {
          rule = "Host(`auth.${const.domain}`)";
          entryPoints = [ "websecure" ];
          service = "authelia";
          tls = { };
        };
        services.authelia.loadBalancer = {
          servers = [ { url = "http://127.0.0.1:${authelia_port}"; } ];
          healthCheck.path = "/api/health";
        };
      };
  };
}
