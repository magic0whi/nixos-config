# NOTE: Many CN services use HTTPDNS, they shadows the real domain in sing-box dashboard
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
  shared_cfg = {
    dns.rules = lib.mkOrder realIpPri (
      lib.singleton {
        action = "evaluate";
        server = out;
      }
      ++ mylib.mkSbRules true out [ { rule_set = [ "geosite-cn" ]; } ]
      ++ lib.singleton {
        match_response = true;
        rule_set = "geoip-cn";
        action = "respond";
      }
    );
    route.rule_set = map (rule_set: ruleSetCfg.defaultCfg // rule_set) [
      {
        tag = "geoip-cn";
        url = "${ruleSetCfg.urlPrefix}/geo/geoip/cn.srs";
      }
      {
        tag = "geosite-cn";
        url = "${ruleSetCfg.urlPrefix}/geo/geosite/cn.srs";
      }
    ];
  };
in
lib.mkMerge [
  shared_cfg
  (
    if isRouter then
      # On low-end devices like VisionFive2, even final is "Direct", every Direct
      # TCP flow is still spliced through sing-box's redirect server, this causes
      # one U74 core caps at ~250 Mbps. Using `auto_redirect's `bypass` action so
      # the kernel forwards them instead.
      # NOTE: Unlike the TUN's `route_exclude_address_set = [geoip-cn]`, which
      # would bypass sing-box at all, this runs after the earlier no-sniff rules
      # (reject, HTTPDNS blocks, ...).
      # WARN: The bypass matches the destination IP, so CN domains must resolve
      # to real IPs
      {
        route = {
          # NOTE: `bypass` needs pre-match, so it must stay BEFORE the sniff rule
          rules = lib.mkOrder noSniffPri (
            mylib.mkSbRules' false { action = "bypass"; } (lib.singleton { rule_set = [ "geoip-cn" ]; })
          );
        };
      }
    else
      {
        route = {
          rules =
            let
              mkSbRules = mylib.mkSbRules false;
            in
            lib.mkMerge [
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
  )
]
