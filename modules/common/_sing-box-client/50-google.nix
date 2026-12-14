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

  out = "Google";
  rules = [
    {
      # Chrome Safe Browsing OHTTP relay (not yet in geosite-google)
      domain_suffix = [ "google.fastly-edge.com" ];
    }
    {
      rule_set = [
        "geosite-google"
        "geosite-youtube"
      ];
    }
  ];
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
        (lib.mkOrder
          # noSniffPri
          sniffPri
          (mkSbRules out [ { rule_set = [ "geoip-google" ]; } ])
        )
        (lib.mkOrder sniffPri (mkSbRules out rules))
      ];
    rule_set =
      let
        inherit (ruleSetCfg) urlPrefix defaultCfg;
      in
      map (rule_set: defaultCfg // rule_set) [
        {
          tag = "geoip-google";
          url = "${urlPrefix}/geo/geoip/google.srs";
        }
        {
          tag = "geosite-google";
          url = "${urlPrefix}/geo/geosite/google.srs";
        }
        {
          tag = "geosite-youtube";
          url = "${urlPrefix}/geo/geosite/youtube.srs";
        }
      ];
  };
}
