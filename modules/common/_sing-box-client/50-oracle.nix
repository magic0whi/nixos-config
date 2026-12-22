{
  dnsServerCfg,
  isFakeIP,
  lib,
  mylib,
  ruleSetCfg,
  selectorCfg,
  realIpPri,
  fakeIpPri,
  mkFakeIpRules,
  sniffPri,
  ...
}:
let

  out = "Oracle";
  rules = [ { rule_set = [ "geosite-oracle" ]; } ];
in
{
  dns =
    if isFakeIP then
      { rules = lib.mkOrder realIpPri (mkFakeIpRules rules); }
    else
      {
        servers = lib.singleton (
          dnsServerCfg.direct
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
      default = "Direct";
    }
  );
  route = {
    rules = lib.mkOrder sniffPri (
      # TODO: TEST: Pin to IPv4: signup-api is IPv4-only while the Akamai front end is dual-stack, and a v4/v6 mix within one
      # session fails card verification with "A network change was detected"
      mylib.mkSbRules' false {
        action = "resolve";
        strategy = "ipv4_only";
      } rules
      ++ mylib.mkSbRules false out rules
    );
    rule_set = lib.singleton (
      ruleSetCfg.defaultCfg
      // {
        tag = "geosite-oracle";
        url = "${ruleSetCfg.urlPrefix}/geo/geosite/oracle.srs";
      }
    );
  };
}
