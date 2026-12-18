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

  out = "PayPal";
  rules = [
    # Marqeta: card issuing/processing (PayPal/Venmo debit cards)
    { domain_suffix = "marqeta.com"; }
    { rule_set = "geosite-paypal"; }
    {
      domain_suffix = [
        "paypal.co.uk"
        "joinhoney.com" # PayPal Honey
        "paypal-api.arkoselabs.com" # Arkose Labs: PayPal fraud/bot challenge
        "paypal-api.arkose.com.cn" # Arkose Labs: PayPal China fallback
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
      default = "UnitedKingdom";
    }
  );
  route = {
    rules = lib.mkOrder sniffPri (mylib.mkSbRules false out rules);
    rule_set = lib.singleton (
      ruleSetCfg.defaultCfg
      // {
        tag = "geosite-paypal";
        url = "${ruleSetCfg.urlPrefix}/geo/geosite/paypal.srs";
      }
    );
  };
}
