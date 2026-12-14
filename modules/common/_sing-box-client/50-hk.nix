{
  isFakeIP,
  lib,
  mylib,
  ruleSetCfg,
  realIpPri,
  fakeIpPri,
  mkFakeIpRules,
  sniffPri,
  ...
}:
let

  out = "HongKong";
  rules = [
    { domain_suffix = "carousell.com.hk"; }
    {
      rule_set = [
        "geosite-hketgroup"
        "geosite-line"
      ];
    }
  ];
in
{
  dns.rules =
    if isFakeIP then
      lib.mkOrder realIpPri (mkFakeIpRules rules)
    else
      lib.mkOrder fakeIpPri (mylib.mkSbRules true out rules);
  route = {
    rules = lib.mkOrder sniffPri (mylib.mkSbRules false out rules);
    rule_set =
      let
        inherit (ruleSetCfg) urlPrefix defaultCfg;
      in
      map (rule_set: defaultCfg // rule_set) [
        {
          tag = "geosite-hketgroup";
          url = "${urlPrefix}/geo/geosite/hketgroup.srs";
        }
        {
          tag = "geosite-line";
          url = "${urlPrefix}/geo/geosite/line.srs";
        }
      ];
  };
}
