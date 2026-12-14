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

  out = "Meta";
  rules = [ { rule_set = [ "geosite-meta" ]; } ];
in
{
  dns =
    if isFakeIP then
      { rules = lib.mkOrder realIpPri (mkFakeIpRules rules); }
    else
      {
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
  route = {
    rules =
      let
        mkSbRules = mylib.mkSbRules false;
      in
      lib.mkMerge [
        (lib.mkOrder noSniffPri (mkSbRules out [ { rule_set = [ "geoip-facebook" ]; } ]))
        (lib.mkOrder sniffPri (mkSbRules out rules))
      ];
    rule_set =
      let
        inherit (ruleSetCfg) urlPrefix defaultCfg;
      in
      map (rule_set: defaultCfg // rule_set) [
        {
          tag = "geoip-facebook";
          url = "${urlPrefix}/geo/geoip/facebook.srs";
        }
        {
          tag = "geosite-meta";
          url = "${urlPrefix}/geo/geosite/meta.srs";
        }
      ];
  };
}
