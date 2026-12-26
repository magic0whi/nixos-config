# NOTE: Many CN services use HTTPDNS, they shadows the real domain in sing-box dashboard
{
  lib,
  mylib,
  ruleSetCfg,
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
    rule_set = map (rule_set: ruleSetCfg.defaultCfg // rule_set) [
      {
        tag = "geoip-cn";
        url = "${ruleSetCfg.urlPrefix}/geo/geoip/cn.srs";
      }
      {
        tag = "geosite-cn";
        url = "${ruleSetCfg.urlPrefix}/geo/geosite/cn.srs";
      }
    ];
    rules = lib.mkMerge [
      # On low-end devices like VisionFive2, even with `out`, every TCP flow is
      # still spliced through sing-box's redirect server, this caps one U74 core
      # at ~250 Mbps. With `auto_redirect` on, `bypass` lets the kernel forward
      # them in pre-match instead
      #
      # NOTE: Unlike the TUN's `route_exclude_address_set = [geoip-cn]`, which
      # would bypass sing-box at all, this runs after the earlier no-sniff rules
      # (reject, HTTPDNS blocks, ...).
      #
      # WARN: The bypass matches the destination IP, so CN domains must resolve
      # to real IPs (see `dns.rules` above)
      # NOTE: `bypass` needs pre-match, so it must stay BEFORE the sniff rule
      (lib.mkOrder noSniffPri (
        mylib.mkSbRules' false {
          action = "bypass";
          outbound = out; # fallback if without `auto_redirect`
        } [ { rule_set = [ "geoip-cn" ]; } ]
      ))
      # Gateways already end with `final = "Direct"`
      (lib.mkIf (!isRouter) (lib.mkOrder sniffPri (mylib.mkSbRules false out rules)))
    ];
  };
}
