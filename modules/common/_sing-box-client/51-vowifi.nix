{
  dnsServerCfg,
  isFakeIP,
  lib,
  mylib,
  selectorCfg,
  realIpPri,
  fakeIpPri,
  noSniffPri,
  mkFakeIpRules,
  ...
}:
let

  out = "VoWiFi";
  rules = lib.singleton {
    domain = [ "gspe1-ssl.ls.apple.com" ];
    domain_suffix = [
      "3gppnetwork.org"
      "jibecloud.net"
      "ee.co.uk"
      "hkcsl.com"
    ];
  };
in
{
  dns =
    if isFakeIP then
      { rules = lib.mkOrder realIpPri (mkFakeIpRules rules); }
    else
      {
        # NOTE: The 8.8.8.8 cannot access if use Direct outbound
        servers = lib.singleton (
          dnsServerCfg.default
          // {
            tag = out;
            detour = out;
          }
        );
        rules = lib.mkOrder fakeIpPri (mylib.mkSbRules true out rules);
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
    lib.mkOrder noSniffPri (
      mkSbRules out (
        rules
        ++ [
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
      )
    );
}
