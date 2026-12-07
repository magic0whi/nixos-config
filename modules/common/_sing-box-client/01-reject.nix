{
  const,
  lib,
  mylib,
  ruleSetCfg,
  ...
}:
let
  pri = 0.01;
  realip_pri = pri * const.sb.dnsFakeIpPri;
  # fakeip_pri = pri * (2000 - const.sb.dnsFakeIpPri) + const.sb.dnsFakeIpPri;
  no_sniff_pri = pri * const.sb.routeSniffPri;
  sniff_pri = pri * (2000 - const.sb.routeSniffPri) + const.sb.routeSniffPri;

  defCfg.action = "reject";
  rules = [
    {
      domain_suffix = [
        "2miners.com"
        "donate.v2.xmrig"
        "supportxmr.com"
      ];
    }
    {
      # HTTPDNS missing from geosite-httpdns-cn
      domain = [
        # Alipay
        "amdc.alipay.com"
        "amdc.alipaydns.com"
        "amdc-sibling.alipay.com.cn"
        "amdc-sibling.alipaydns.com"
        "amdc-v6.alipaydns.com"

        # Wechat
        "dns.wechat.com"
      ];
    }
    {
      rule_set = [
        "geosite-httpdns-cn"
        "geosite-pcdn"
      ];
    }
  ];
in
{
  dns.rules = lib.mkOrder realip_pri (mylib.mkSbRules' true defCfg rules);
  route = {
    rules =
      let
        mkSbRules' = mylib.mkSbRules' false;
      in
      lib.mkMerge [
        (lib.mkOrder no_sniff_pri (
          mkSbRules' defCfg (
            lib.singleton {
              process_name = [
                "xmrig"
                "xmrig.exe"
              ];
            }
          )
        ))
        (lib.mkOrder sniff_pri (
          mkSbRules' defCfg (
            rules
            # Block plain HTTP (detected by sniffing)
            ++ lib.singleton {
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
          )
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
      {
        tag = "geosite-httpdns-cn";
        url = "${ruleSetCfg.urlPrefix}/geo/geosite/category-httpdns-cn.srs";
      }
      {
        tag = "geosite-pcdn";
        url = "https://raw.githubusercontent.com/DDCHlsq/sing-ruleset/ruleset/pcdn.srs";
      }
    ];
  };
}
