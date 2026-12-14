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
  ...
}:
let

  out = "Game";
  super_rules = [
    {
      pri = realIpPri;
      out = "Direct";
      rules = [ { rule_set = "geosite-category-game-platforms-download"; } ];
    }
    {
      pri = fakeIpPri;
      inherit out;
      rules = [ { rule_set = "geosite-category-games"; } ];
    }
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
    rules = lib.mkMerge (
      map (
        super_rule:
        lib.mkIf (!isFakeIP || super_rule.pri == realIpPri) (
          lib.mkOrder super_rule.pri (mylib.mkSbRules true super_rule.out super_rule.rules)
        )
      ) super_rules
    );
  };
  outbounds = lib.singleton (
    selectorCfg
    // {
      tag = out;
      default = "Default";
    }
  );
  route = {
    rules = lib.mkOrder sniffPri (builtins.concatMap (rules: mylib.mkSbRules false rules.out rules.rules) super_rules);
    rule_set =
      let
        inherit (ruleSetCfg) urlPrefix defaultCfg;
      in
      map (rule_set: defaultCfg // rule_set) [
        {
          tag = "geosite-category-games";
          url = "${urlPrefix}/geo/geosite/category-games.srs";
        }
        {
          tag = "geosite-category-game-platforms-download";
          url = "${urlPrefix}/geo/geosite/category-game-platforms-download.srs";
        }
      ];
  };
}
