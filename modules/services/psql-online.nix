{ const, pkgs, ... }:
{
  # To use it, add `psql-online.service` to a unit's `wants` and `after`
  systemd.services.psql-online = {
    description = "Wait for PostgreSQL (psql.${const.domain}) to be online";
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];
    serviceConfig.Type = "oneshot";

    # NOTE: Don't add `RemainAfterExit` as the check re-runs every time a consumer starts.
    # Disable the start limit: every time a consumer starts this oneshot service
    # also starts again, which counts toward systemd's default `StartLimitBurst=5`
    # per `StartLimitIntervalSec=10s`
    unitConfig.StartLimitIntervalSec = 0;

    script = ''
      echo "Waiting for PostgreSQL (psql.${const.domain}) to be ready..."
      until ${pkgs.postgresql}/bin/pg_isready -h "psql.${const.domain}" -p 5432 -t 5 >/dev/null 2>&1; do
        sleep 2
      done
      echo "PostgreSQL is online."
    '';
  };
}
