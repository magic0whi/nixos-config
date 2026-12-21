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

  out = "Brokerage";
  direct_out = "Direct";
  # Schwab silently drops connections from hosting/VPN IP ranges
  direct_rules = lib.singleton { domain_regex = [ ''^(update-)?thinkorswim-desktop.*\.schwab\.com$'' ]; };
  rules = lib.singleton {
    rule_set = [
      "geosite-ibkr"
      "geosite-schwab"
    ];
  };
in
{

  dns =
    if isFakeIP then
      { rules = lib.mkOrder realIpPri (mkFakeIpRules (direct_rules ++ rules)); }
    else
      {
        servers = lib.singleton (
          dnsServerCfg.direct
          // {
            tag = out;
            detour = out;
          }
        );
        rules = lib.mkMerge [
          (lib.mkOrder realIpPri (mylib.mkSbRules true direct_out direct_rules))
          (lib.mkOrder fakeIpPri (mylib.mkSbRules true out rules))
        ];
      };
  outbounds = lib.singleton (
    selectorCfg
    // {
      tag = out;
      default = "Direct";
    }
  );
  route = {
    rules =
      let
        mkSbRules = mylib.mkSbRules false;
      in
      lib.mkMerge [
        (lib.mkOrder noSniffPri (
          mkSbRules out (
            lib.singleton {
              rule_set = [
                "asn-ibkr-as9096"
                "asn-ibkr-as9468"
                "asn-ibkr-as27163"
                "asn-ibkr-as40711"
              ];
            }
          )
        ))

        (lib.mkOrder sniffPri (mkSbRules direct_out direct_rules ++ mkSbRules out rules))
      ];
    rule_set =
      let
        inherit (ruleSetCfg) urlPrefix defaultCfg;
      in
      map (rule_set: defaultCfg // rule_set) [
        {
          tag = "asn-ibkr-as9096";
          url = "${urlPrefix}/asn/AS9096.srs";
        }
        {
          tag = "asn-ibkr-as9468";
          url = "${urlPrefix}/asn/AS9468.srs";
        }
        {
          tag = "asn-ibkr-as27163";
          url = "${urlPrefix}/asn/AS27163.srs";
        }
        {
          tag = "asn-ibkr-as40711";
          url = "${urlPrefix}/asn/AS40711.srs";
        }

        {
          tag = "geosite-schwab";
          url = "${urlPrefix}/geo/geosite/schwab.srs";
        }
        {
          tag = "geosite-ibkr";
          url = "${urlPrefix}/geo/geosite/ibkr.srs";
        }
      ];
  };
}
