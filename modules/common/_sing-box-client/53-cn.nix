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
  geoip-cn_rule_set = {
    tag = "geoip-cn";
    url = "${ruleSetCfg.urlPrefix}/geo/geoip/cn.srs";
  };
in
if isRouter then
  # Gateway: `final` is already Direct, but every Direct TCP flow is still spliced
  # through sing-box's redirect server, on VisionFive2 this cause one U74 core
  # caps that at ~250 Mbps. `bypass` CN IPs in auto_redirect's pre-match so the
  # kernel forwards them instead. Unlike the TUN's `route_exclude_address_set`
  # (used on clients), this runs after the earlier no-sniff rules (01-reject'
  # s HTTPDNS blocks, 25-*), but before every sniff-stage rule (e.g. 26-untrusted)
  {
    route = {
      rule_set = lib.singleton (ruleSetCfg.defaultCfg // geoip-cn_rule_set);
      # NOTE: `bypass` needs pre-match, so it must stay BEFORE the sniff rule
      rules = lib.mkOrder noSniffPri (
        mylib.mkSbRules' false { action = "bypass"; } (lib.singleton { rule_set = [ "geoip-cn" ]; })
      );
    };
  }
else
  {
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
          geoip-cn_rule_set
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
