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

  out = "Germany";
  rules = [
    {
      domain_suffix = [
        "bonify.de"
        "bybit.eu"
        "tink.com" # Easy bank transfer
        "bunq.com"
        "deepl.com" # German service
      ];
    }
    { rule_set = "geosite-n26"; }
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
    rule_set = lib.singleton (
      ruleSetCfg.defaultCfg
      // {
        tag = "geosite-n26";
        url = "${ruleSetCfg.urlPrefix}/geo/geosite/n26.srs";
      }
    );
  };
}
