{ const, pkgs, ... }:
{
  # To use it, add `ldap-online.service` to a unit's `wants` and `after`
  systemd.services.ldap-online = {
    description = "Wait for LDAP (ldap.${const.domain}) to be online";
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];
    serviceConfig.Type = "oneshot";

    # NOTE: Don't add `RemainAfterExit` as the check re-runs every time a consumer starts.
    # Disable the start limit: every time a consumer starts this oneshot service
    # also starts again, which counts toward systemd's default `StartLimitBurst=5`
    # per `StartLimitIntervalSec=10s`
    unitConfig.StartLimitIntervalSec = 0;

    # LDAP may sit behind a reverse proxy (e.g. Traefik), which accepts TCP connections before slapd is up, so `nc -z`
    # is not enough; do a real (anonymous rootDSE) LDAP query instead
    script = ''
      echo "Waiting for LDAP (ldap.${const.domain}) to be ready..."
      until ${pkgs.openldap}/bin/ldapsearch -x -H 'ldaps://ldap.${const.domain}' -b "" -s base -o nettimeout=5 \
        >/dev/null 2>&1; do
        sleep 2
      done
      echo "LDAP is online."
    '';
  };
}
