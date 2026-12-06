{
  const,
  dnsServerCfg,
  isFakeIP,
  lib,
  mylib,
  selectorCfg,
  ...
}:
let
  pri = 0.50;
  fakeip_pri = pri * (2000 - const.sb.dnsFakeIpPri) + const.sb.dnsFakeIpPri;
  sniff_pri = pri * (2000 - const.sb.routeSniffPri) + const.sb.routeSniffPri;

  out = "Trading212";
  rules = lib.singleton {
    domain_regex = ''trading212equities\.s3\.\S+\.amazonaws\.com'';
    domain_suffix = "trading212.com";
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
    rules = lib.mkOrder fakeip_pri (mylib.mkSbRules true out rules);
  };
  outbounds = lib.singleton (
    selectorCfg
    // {
      tag = out;
      default = "UnitedKingdom";
    }
  );
  route.rules = lib.mkOrder sniff_pri (mylib.mkSbRules false out rules);
}
