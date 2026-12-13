{ lib, const, ... }:
{
  services.authelia.instances.main.settings.identity_providers.oidc.clients =
    let
      mk_client = name: port: secret: {
        client_id = "garage-ui_${lib.toLower name}";
        client_name = "Garage UI (${name})";
        client_secret = secret;
        redirect_uris = map (hostname: "https://${hostname}.garage.${const.domain}${port}/auth/oidc/callback") (
          const.networking.findAllHostContains ".garage"
        );
        scopes = [
          "openid"
          "profile"
          "email"
          "groups"
        ];
      };
    in
    [
      (mk_client "Desktop" ""
        const.hashes.authelia.oidc.garage-ui.desktop
      )
      (mk_client "GCP" ":8443"
        const.hashes.authelia.oidc.garage-ui.gcp
      )
    ];
}
