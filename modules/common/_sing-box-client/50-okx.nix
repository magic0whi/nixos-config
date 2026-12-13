{
  const,
  dnsServerCfg,
  isFakeIP,
  lib,
  mylib,
  ruleSetCfg,
  selectorCfg,
  ...
}:
let
  pri = 0.50;
  realip_pri = pri * const.sb.dnsFakeIpPri;
  fakeip_pri = pri * (2000 - const.sb.dnsFakeIpPri) + const.sb.dnsFakeIpPri;
  sniff_pri = pri * (2000 - const.sb.routeSniffPri) + const.sb.routeSniffPri;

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
  dns = {
    servers = lib.mkIf (!isFakeIP) (
      lib.singleton (
        dnsServerCfg.default
        // {
          tag = out;
          detour = out;
        }
      )
    );
    rules =
      let
        mkSbRules = mylib.mkSbRules true;
      in
      lib.mkMerge [
        (lib.mkOrder realip_pri (
          if isFakeIP then
            builtins.concatMap (cfg: mylib.mkSbRules' true cfg cn_override_rules) const.sb.fakeIpCfg
          else
            mkSbRules out cn_override_rules
        ))
        (lib.mkIf (!isFakeIP) (lib.mkOrder fakeip_pri (mkSbRules out rules)))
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
    rules = lib.mkOrder sniff_pri (mylib.mkSbRules false out (cn_override_rules ++ rules));
    rule_set = lib.singleton (
      ruleSetCfg.defaultCfg
      // {
        tag = "geosite-okx";
        url = "${ruleSetCfg.urlPrefix}/geo/geosite/okx.srs";
      }
    );
  };
}
