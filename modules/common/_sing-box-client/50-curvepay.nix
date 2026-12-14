{
  dnsServerCfg,
  isFakeIP,
  lib,
  mylib,
  selectorCfg,
  fakeIpPri,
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
  dns = lib.mkIf (!isFakeIP) {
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
