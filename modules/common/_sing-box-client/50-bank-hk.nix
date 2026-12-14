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
  dns =
    if isFakeIP then
      { rules = lib.mkOrder realIpPri (mkFakeIpRules (cn_override_rules ++ rules)); }
    else
      {
        servers = lib.singleton (
          dnsServerCfg.direct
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
      default = "Direct";
    }
  );
  route = {
    rules = lib.mkOrder sniffPri (mylib.mkSbRules false out (cn_override_rules ++ rules));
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
