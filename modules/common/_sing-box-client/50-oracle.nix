{
  dnsServerCfg,
  isFakeIP,
  lib,
  mylib,
  ruleSetCfg,
  selectorCfg,
  fakeIpPri,
  sniffPri,
  ...
}:
let

  out = "Oracle";
  rules = [ { rule_set = [ "geosite-oracle" ]; } ];
in
{
  dns = lib.mkIf (!isFakeIP) {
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
    rules = lib.mkOrder sniffPri (mylib.mkSbRules false out rules);
    rule_set = lib.singleton (
      ruleSetCfg.defaultCfg
      // {
        tag = "geosite-oracle";
        url = "${ruleSetCfg.urlPrefix}/geo/geosite/oracle.srs";
      }
    );
  };
}
