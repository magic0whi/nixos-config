{
  const,
  lib,
  mylib,
  ruleSetCfg,
  selectorCfg,
  ...
}:
let
  pri = 0.24;
  pri_httpdns = 0.529;
  mk_sniff_pri = pri: pri * (2000 - const.sb.routeSniffPri) + const.sb.routeSniffPri;

  out = "Untrusted";
in
{
  outbounds = lib.singleton (
    selectorCfg
    // {
      tag = out;
      default = "Block";
    }
  );
  route = {
    rules =
      let
        mkSbRules = mylib.mkSbRules false;
      in
      lib.mkMerge [
        # Plain HTTP (detected by sniffing)
        (lib.mkOrder (mk_sniff_pri pri) (
          mkSbRules out [
            {
              type = "logical";
              mode = "and";
              rules = [
                { protocol = "http"; }
                {
                  # Connectivity checks (captive portal detection, etc.) and CA OCSP/CRL checks are plain HTTP
                  invert = true;
                  rule_set = [
                    "geosite-category-cas"
                    "geosite-connectivity-check"
                  ];
                }
                {
                  # Windows CTL updates (plain HTTP) and WeChat/Weixin MMTLS short-link (HTTP framing on port 80)
                  invert = true;
                  domain = [ "ctldl.windowsupdate.com" ];
                  domain_suffix = [
                    "wechat.com"
                    "weixin.qq.com"
                  ];
                }
              ];
            }
          ]
        ))
        # Bare-IP connections
        (lib.mkOrder (mk_sniff_pri pri_httpdns) (
          mkSbRules out [
            {
              type = "logical";
              mode = "and";
              rules = [
                # NOTE: Wechat will randomly pick port to perform HTTPDNS queries
                # Ports utilized by Wechat's HTTPDNS
                # {
                #   port = [
                #     80
                #     443
                #     853
                #     8053
                #     8080
                #     8443
                #   ];
                # }
                # Selects bare-IP connections
                {
                  invert = true;
                  domain_regex = [ ".+" ];
                }
                {
                  invert = true;
                  ip_is_private = true;
                }
              ];
            }
          ]
        ))
      ];
    rule_set = map (cfg: ruleSetCfg.defaultCfg // cfg) [
      {
        tag = "geosite-category-cas";
        url = "${ruleSetCfg.urlPrefix}/geo/geosite/category-cas.srs";
      }
      {
        tag = "geosite-connectivity-check";
        url = "${ruleSetCfg.urlPrefix}/geo/geosite/connectivity-check.srs";
      }
    ];
  };
}
