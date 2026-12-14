{
  dnsServerCfg,
  isFakeIP,
  lib,
  mylib,
  ruleSetCfg,
  selectorCfg,
  realIpPri,
  fakeIpPri,
  sniffPri,
  mkFakeIpRules,
  ...
}:
let

  out = "OKX";
  cn_override_rules = [ (import ./_okx.nix) ];
  rules = [
    {
      domain = [ "okg-pri-fra.s3.eu-central-1.amazonaws.com" ];
      domain_suffix = [
        "cnouyi.pizza"
        "gnmobile1.com" # OKX fallback mirrors, not in geosite-cn
        "gnmobile2.com"
        "okcoin.com"
        "okg.com"
        "ouyich.biz"
        "ouyizh.co"
        "yiym1eo.com"
      ];
    }
    { rule_set = "geosite-okx"; }
  ];
in
{
  dns =
    if isFakeIP then
      { rules = lib.mkOrder realIpPri (mkFakeIpRules (cn_override_rules ++ rules)); }
    else
      {
        servers = lib.singleton (
          dnsServerCfg.default
          // {
            tag = out;
            detour = out;
          }
        );
        rules =
          let
            mkSbRules = mylib.mkSbRules true;
          in
          lib.mkMerge [
            (lib.mkOrder realIpPri (mkSbRules out cn_override_rules))
            (lib.mkOrder fakeIpPri (mkSbRules out rules))
          ];
      };
  outbounds = lib.singleton (
    selectorCfg
    // {
      tag = out;
      default = "Default";
    }
  );
  route = {
    rules = lib.mkOrder sniffPri (mylib.mkSbRules false out (cn_override_rules ++ rules));
    rule_set = lib.singleton (
      ruleSetCfg.defaultCfg
      // {
        tag = "geosite-okx";
        url = "${ruleSetCfg.urlPrefix}/geo/geosite/okx.srs";
      }
    );
  };
}
