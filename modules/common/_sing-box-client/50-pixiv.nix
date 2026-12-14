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

  out = "Pixiv";
  rules = [ { rule_set = "geosite-pixiv"; } ];
in
{
  dns = lib.mkIf (!isFakeIP) {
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
      default = "HongKong";
    }
  );
  route = {
    rules = lib.mkOrder sniffPri (mylib.mkSbRules false out rules);
    rule_set = lib.singleton (
      ruleSetCfg.defaultCfg
      // {
        tag = "geosite-pixiv";
        url = "${ruleSetCfg.urlPrefix}/geo/geosite/pixiv.srs";
      }
    );
  };
}
