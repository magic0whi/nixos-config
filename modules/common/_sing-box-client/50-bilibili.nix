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
  noSniffPri,
  sniffPri,
  ...
}:
let

  out = "Bilibili";
  rules = [ { rule_set = [ "geosite-bilibili" ]; } ];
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
    rule_set =
      let
        inherit (ruleSetCfg) urlPrefix defaultCfg;
      in
      map (rule_set: defaultCfg // rule_set) [
        {
          tag = "geoip-bilibili";
          url = "${urlPrefix}/geo-lite/geoip/bilibili.srs";
        }
        {
          tag = "geosite-bilibili";
          url = "${urlPrefix}/geo/geosite/bilibili.srs";
        }
      ];
    rules =
      let
        mkSbRules = mylib.mkSbRules false;
      in
      lib.mkMerge [
        (lib.mkOrder noSniffPri (mkSbRules out [ { rule_set = [ "geoip-bilibili" ]; } ]))
        (lib.mkOrder sniffPri (mkSbRules out rules))
      ];
  };
}
