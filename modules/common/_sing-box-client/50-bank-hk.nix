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

  out = "BankHK";
  cn_override_rules = [ (import ./_alipayhk.nix) ];
  rules = [
    {
      domain_suffix = [
        "octopuscards.com"
        "octopus-cards.com"
        "octopus.com.hk"

        "airstarbank.com"
        "antbank.hk"
        "asia.ccb.com"
        "welab.bank"
        "za.group"
      ];
    }
    {
      rule_set = [
        "geosite-boc!cn"
        "geosite-ccb!cn"
        "geosite-citic!cn"
        "geosite-icbc!cn"
        "geosite-alibaba!cn"
      ];
    }
  ];
in
{
  dns = {
    servers = lib.mkIf (!isFakeIP) (
      lib.singleton (
        dnsServerCfg.direct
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
      default = "Direct";
    }
  );
  route = {
    rules = lib.mkOrder sniff_pri (mylib.mkSbRules false out (cn_override_rules ++ rules));
    rule_set =
      let
        inherit (ruleSetCfg) urlPrefix defaultCfg;
      in
      map (rule_set: defaultCfg // rule_set) [
        {
          tag = "geosite-boc!cn";
          url = "${urlPrefix}/geo/geosite/boc@!cn.srs";
        }
        {
          tag = "geosite-ccb!cn";
          url = "${urlPrefix}/geo/geosite/ccb@!cn.srs";
        }
        {
          tag = "geosite-citic!cn";
          url = "${urlPrefix}/geo/geosite/citic@!cn.srs";
        }
        {
          tag = "geosite-icbc!cn";
          url = "${urlPrefix}/geo/geosite/icbc@!cn.srs";
        }
        {
          tag = "geosite-alibaba!cn";
          url = "${urlPrefix}/geo/geosite/alibaba@!cn.srs";
        }
      ];
  };
}
