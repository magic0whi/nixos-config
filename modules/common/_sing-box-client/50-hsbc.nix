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

  out = "HSBC";
  rules = [
    {
      domain_suffix = [
        "checkfreeweb.com" # HSBC US Bank-to-Bank
        "firstdata.com" # HSBC US credit card
        "d3ksttzjeov72n.cloudfront.net" # firstdata

        # Third-party services
        "adobesign.com" # Document sign
        "mdes.mastercard.com" # Mastercard MDES / 3-D Secure
        "liveperson.com" # LivePerson chat assets
        "tiqcdn.com" # Tealium tag manager
        "tealiumiq.com" # Tealium collect / visitor service
        "c-hsbc.lytics.io" # Lytics CDP (HSBC-specific)
        "walkme.com" # WalkMe in-app guidance

        # Ten Group: HSBC Premier lifestyle concierge
        "tenconcierge.com"
        "tenplatform.com"
        "tensrv.com"
      ];
    }
    {
      type = "logical";
      mode = "and";
      rules = [
        {
          rule_set = [
            "geosite-hsbc"
            "geosite-liveperson"
          ];
        }
        {
          invert = true;
          rule_set = [ "geosite-hsbc-cn" ];
        }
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
    rule_set =
      let
        inherit (ruleSetCfg) urlPrefix defaultCfg;
      in
      map (rule_set: defaultCfg // rule_set) [
        {
          tag = "geosite-hsbc";
          url = "${urlPrefix}/geo/geosite/hsbc.srs";
        }
        {
          tag = "geosite-hsbc-cn";
          url = "${urlPrefix}/geo/geosite/hsbc-cn.srs";
        }
        {
          tag = "geosite-liveperson";
          url = "${urlPrefix}/geo/geosite/liveperson.srs";
        }
      ];
  };
}
