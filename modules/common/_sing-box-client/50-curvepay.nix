{
  dnsServerCfg,
  isFakeIP,
  lib,
  mylib,
  selectorCfg,
  realIpPri,
  fakeIpPri,
  mkFakeIpRules,
  sniffPri,
  ...
}:
let

  out = "CurvePay";
  rules = lib.singleton {
    domain_suffix = [
      "curve.app"
      "curve.com"
      "curve.api.kustomerapp.com"
      "imaginecurve.com"
    ];
  };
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
  route.rules = lib.mkOrder sniffPri (mylib.mkSbRules false out rules);
}
