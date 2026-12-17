{ const, pkgs, ... }:
{
  # To use it, add `authelia-online.service` to a unit's `wants` and `after`
  systemd.services.authelia-online = {
    description = "Wait for Authelia (auth.${const.domain}) to be online";
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];
    serviceConfig.Type = "oneshot";

    # NOTE: Don't add `RemainAfterExit` as the check re-runs every time a consumer starts.
    # Disable the start limit: every time a consumer starts this oneshot service
    # also starts again, which counts toward systemd's default `StartLimitBurst=5`
    # per `StartLimitIntervalSec=10s`
    unitConfig.StartLimitIntervalSec = 0;

    script = ''
      echo "Waiting for Authelia (auth.${const.domain}) to be ready..."
      until ${pkgs.curl}/bin/curl -sSf \
        "https://auth.${const.domain}/.well-known/openid-configuration" >/dev/null; do
        sleep 2
      done
      echo "Authelia is online."
    '';
  };
}
