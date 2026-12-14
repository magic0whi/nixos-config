{
  dnsServerCfg,
  isFakeIP,
  lib,
  mylib,
  ruleSetCfg,
  selectorCfg,
  isRouter,
  realIpPri,
  fakeIpPri,
  noSniffPri,
  sniffPri,
  mkFakeIpRules,
  ...
}:
let

  out = "Apple";
  super_rules = [
    {
      inherit out;
      rules = [ { rule_set = [ "geosite-apple" ]; } ];
    }
    {
      out = "AppleUpdate";
      rules = [ { rule_set = [ "geosite-apple-update" ]; } ];
    }
  ];

in
{
  dns =
    if isFakeIP then
      { rules = lib.mkOrder realIpPri (mkFakeIpRules (builtins.concatMap (rule: rule.rules) super_rules)); }
    else
      {
        servers = map (
          rule:
          dnsServerCfg.direct
          // {
            tag = rule.out;
            detour = rule.out;
          }
        ) super_rules;
        rules = lib.mkOrder fakeIpPri (builtins.concatMap (rules: mylib.mkSbRules true rules.out rules.rules) super_rules);
      };
  outbounds = map (
    rule:
    selectorCfg
    // {
      tag = rule.out;
      default = "Direct";
    }
  ) super_rules;
  route = {
    rules =
      let
        mkSbRules = mylib.mkSbRules false;
      in
      lib.mkMerge (
        [
          (lib.mkOrder noSniffPri (
            mkSbRules out (
              lib.singleton {
                rule_set =
                  lib.singleton "asn-apple-as6185"
                  # Some IPs are used by DNSPod (e.g. 17.248.225.44)
                  ++ lib.optionals (!isRouter) [
                    "asn-apple-as714"
                    "geoip-apple"
                  ];
              }
            )
          ))
        ]
        ++ (map (rules: lib.mkOrder sniffPri (mkSbRules rules.out rules.rules)) super_rules)
      );
    rule_set =
      let
        inherit (ruleSetCfg) urlPrefix defaultCfg;
      in
      map (rule_set: defaultCfg // rule_set) (
        [
          {
            tag = "asn-apple-as6185";
            url = "${urlPrefix}/asn/AS6185.srs";
          }
          {
            tag = "geosite-apple";
            url = "${urlPrefix}/geo/geosite/apple.srs";
          }
          {
            tag = "geosite-apple-update";
            url = "${urlPrefix}/geo/geosite/apple-update.srs";
          }
        ]
        ++ lib.optionals (!isRouter) [
          {
            tag = "asn-apple-as714";
            url = "${urlPrefix}/asn/AS714.srs";
          }
          {
            tag = "geoip-apple";
            url = "${urlPrefix}/geo-lite/geoip/apple.srs";
          }
        ]
      );
  };
}
