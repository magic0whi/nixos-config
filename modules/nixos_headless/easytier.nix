{
  config,
  lib,
  pkgs,
  ...
}:
let
  nic_name = config.services.easytier.instances.main.extraSettings.flags.dev_name;
in
{
  # To use it, add `easytier-online.service` to a unit's `wants` and `after`
  systemd.services.easytier-online =
    let
      et = config.vars.hostAddrs.${config.networking.hostName}.easytier;
    in
    lib.mkIf config.services.easytier.enable {
      description = "Wait for EasyTier (${nic_name}) interface addresses to be ready";
      wants = [ "easytier-main.service" ];
      after = [ "easytier-main.service" ];
      serviceConfig.Type = "oneshot";

      # NOTE: Don't add `RemainAfterExit` as the check re-runs every time a consumer starts.
      # Disable the start limit: every time a consumer starts this oneshot service
      # also starts again, which counts toward systemd's default `StartLimitBurst=5`
      # per `StartLimitIntervalSec=10s`
      unitConfig.StartLimitIntervalSec = 0;

      script =
        let
          checks =
            lib.optional et.hasIpv4 ''[ -n "$(${pkgs.iproute2}/bin/ip -4 -o addr show dev ${nic_name} to ${et.ipv4NoCidr}/32 2>/dev/null)" ]''
            ++ lib.optional et.hasIpv6 ''[ -n "$(${pkgs.iproute2}/bin/ip -6 -o addr show dev ${nic_name} to ${et.ipv6NoCidr}/128 2>/dev/null)" ]'';
        in
        ''
          echo "Waiting for EasyTier (${nic_name}) addresses to be ready..."
          until ${lib.concatStringsSep " && " (if checks != [ ] then checks else [ "true" ])}; do
            sleep 1
          done
          echo "EasyTier (${nic_name}) is online."
        '';
    };

  networking.firewall = {
    extraInputRules = ''
      iifname "${nic_name}" ip daddr 100.100.100.101 accept
    '';
    allowedTCPPortRanges = [
      {
        from = 11010;
        to = 11013;
      }
    ];
    allowedUDPPortRanges = [
      {
        from = 11010;
        to = 11012;
      }
    ];
  };
}
