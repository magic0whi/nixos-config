{
  config,
  lib,
  mylib,
  ruleSetCfg,
  isDarwin,
  isRouter,
  realIpPri,
  noSniffPri,
  sniffPri,
  ...
}:
let
  out = "Direct";
  rules = [ { rule_set = [ "geosite-cn" ]; } ];
in
lib.mkIf (!isRouter) {
  dns.rules = lib.mkOrder realIpPri (
    lib.singleton {
      action = "evaluate";
      server = out;
    }
    ++ mylib.mkSbRules true out rules
    ++ lib.singleton {
      match_response = true;
      rule_set = "geoip-cn";
      action = "respond";
    }
  );
  route = {
    rule_set =
      let
        inherit (ruleSetCfg) urlPrefix defaultCfg;
      in
      map (rule_set: defaultCfg // rule_set) [
        {
          tag = "geoip-cn";
          url = "${urlPrefix}/geo/geoip/cn.srs";
        }
        {
          tag = "geosite-cn";
          url = "${urlPrefix}/geo/geosite/cn.srs";
        }
      ];
    rules =
      let
        mkSbRules = mylib.mkSbRules false;
      in
      lib.mkMerge [
        # Many CN services use HTTPDNS, they shadows the real domain in sing-box dashboard
        (lib.mkOrder noSniffPri (
          mkSbRules out (
            lib.singleton {
              type = "logical";
              mode = "and";
              rules =
                lib.singleton { rule_set = [ "geoip-cn" ]; }
                # Exclude DNS IP so sing-box can still hijack DNS requests on macOS
                ++ lib.optional isDarwin {
                  invert = true;
                  ip_cidr = builtins.head config.networking.dns;
                };
            }
          )
        ))
        (lib.mkOrder sniffPri (mkSbRules out (lib.singleton { rule_set = [ "geosite-cn" ]; })))
      ];
  };
}
