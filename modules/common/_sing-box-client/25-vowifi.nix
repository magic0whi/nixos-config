{
  dnsServerCfg,
  lib,
  mylib,
  selectorCfg,
  realIpPri,
  noSniffPri,
  sniffPri,
  ...
}:
let

  out = "VoWiFi";
  rules = lib.singleton {
    domain_suffix = [
      "3gppnetwork.org"
      "jibecloud.net"
      "ee.co.uk"
      "hkcsl.com"
    ];
  };
in
{
  dns = {
    # NOTE: The 8.8.8.8 cannot access if use Direct outbound
    servers = lib.singleton (
      dnsServerCfg.default
      // {
        tag = out;
        detour = out;
      }
    );
    rules = lib.mkOrder realIpPri (mylib.mkSbRules true out rules);
  };
  outbounds = lib.singleton (
    selectorCfg
    // {
      tag = out;
      default = "Default";
    }
  );
  route.rules =
    let
      mkSbRules = mylib.mkSbRules false;
    in
    lib.mkMerge [
      (lib.mkOrder noSniffPri (
        mkSbRules out [
          {
            network = "udp";
            port = [
              500
              4500
            ];
          }
          {
            network = "tcp";
            port = 143;
          }
        ]
      ))
      (lib.mkOrder sniffPri (mkSbRules out rules))
    ];
}
