# Shoud put before FakeIP; Clash mode
{
  config,
  const,
  lib,
  mylib,
  ruleSetCfg,
  isLinux,
  isMobile,
  realIpPri,
  noSniffPri,
  sniffPri,
  ...
}:
let
  out = "Direct";
  rules = [
    {
      domain = lib.unique (with const.networking.stunServers; udp ++ tcp ++ udpV6);
      domain_suffix = [
        const.cloudDomain
        "syncthing.net"
        "szgjgs.com"
      ];
    }
    {
      rule_set = [
        # UnionPay cards uses cn-smp-paymentservices.apple.com, which resolved
        # to CNIP and rejected by remote
        "geosite-apple@cn"
        "geosite-google-play@cn" # CN GGC nodes (sn-ni5/2x3/j5o) resolve to geoip-cn and are rejected by exit nodes
        "geosite-ifast"
        "geosite-wise"
      ];
    }
  ];
in
{
  dns.rules = lib.mkOrder realIpPri (mylib.mkSbRules true out rules);
  route = {
    rules =
      let
        mkSbRules = mylib.mkSbRules false;
      in
      lib.mkMerge [
        (lib.mkOrder noSniffPri (
          mkSbRules out (
            # BEGIN Processes rules
            [
              # Tor & I2P
              {
                process_name = [
                  "snowflake-pt-client"
                  "snowflake-client.exe"
                  "i2pd"
                  "tor"
                  "tor.exe"
                ];
              }
              { process_path_regex = [ ".*snowflake.*" ]; }
              # Misc
              {
                process_name = [
                  "aria2c"
                  "monerod"
                  "syncthing"
                  "syncthing.exe"
                ];
              }
              { process_path_regex = [ ".*localsend.*" ]; }
            ]
            # Libvirt
            ++ lib.optional (isLinux && (!isMobile) && config.virtualisation.libvirtd.enable) {
              source_ip_cidr = [ const.networking.libvirtNetCidr ];
            }
            # END Processes rules
          )
        ))

        (lib.mkOrder sniffPri (mkSbRules out rules))

        (lib.mkOrder 2000 (mkSbRules out [ { protocol = "ssh"; } ]))
      ];
    rule_set =
      let
        inherit (ruleSetCfg) urlPrefix defaultCfg;
      in
      map (rule_set: defaultCfg // rule_set) [
        {
          tag = "geosite-apple@cn";
          url = "${urlPrefix}/geo/geosite/apple@cn.srs";
        }
        {
          tag = "geosite-google-play@cn";
          url = "${urlPrefix}/geo/geosite/google-play@cn.srs";
        }
        {
          tag = "geosite-ifast";
          url = "${urlPrefix}/geo/geosite/ifast.srs";
        }
        {
          tag = "geosite-wise";
          url = "${urlPrefix}/geo/geosite/wise.srs";
        }
      ];
  };
}
