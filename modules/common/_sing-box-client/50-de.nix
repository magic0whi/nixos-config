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
      domain = [ "s3.ap-southeast-1.amazonaws.com" ]; # Bybit app path-style S3 bucket
      domain_suffix = [
        "bonify.de"
        "bybit.eu"
        "bybitx.global"
        "ng-dex.com"
        "tink.com" # Easy bank transfer
        "bunq.com"
        "deepl.com" # German service
      ];
    }
    {
      rule_set = [
        "geosite-n26"
        "geosite-bybit"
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
          tag = "geosite-bybit";
          url = "${urlPrefix}/geo/geosite/bybit.srs";
        }
        {
          tag = "geosite-n26";
          url = "${urlPrefix}/geo/geosite/n26.srs";
        }
      ];
  };
}
