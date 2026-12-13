{
  const,
  lib,
  mylib,
  ruleSetCfg,
  ...
}:
let
  pri = 0.01;
  httpdns_pri = 0.529;
  realip_pri = pri * const.sb.dnsFakeIpPri;
  # fakeip_pri = pri * (2000 - const.sb.dnsFakeIpPri) + const.sb.dnsFakeIpPri;
  no_sniff_pri = pri * const.sb.routeSniffPri;
  mk_sniff_pri = builtins.mul ((2000 - const.sb.routeSniffPri) + const.sb.routeSniffPri);
  sniff_pri = mk_sniff_pri pri;

  defCfg.action = "reject";
  rules = [
    {
      domain_suffix = [
        # Mining pools
        "2miners.com"
        "donate.v2.xmrig"
        "supportxmr.com"
      ];
      # HTTPDNS missing from geosite-httpdns-cn
      domain = [
        # Alibaba / Taobao / Amap AMDC
        "amdc.m.taobao.com"
        "amdcopen.m.taobao.com"
        "amdc.m.youku.com"
        "amdc.wapa.taobao.com"
        "dispatcher.is.autonavi.com"

        # Alipay
        "amdc.alipay.com"
        "amdc.alipaydns.com"
        "amdc-sibling.alipay.com.cn"
        "amdc-sibling.alipaydns.com"
        "amdc-v6.alipaydns.com"

        # ByteDance HTTPDNS
        "dig.bdurl.net"

        # Present in meta-rules-dat httpdns.srs but not category-httpdns-cn.srs
        "httpdns.calorietech.com"

        # Wechat
        "dns.wechat.com"
        "dns.weixin.qq.com.cn"
      ];
      domain_regex = [
        # ByteDance TNC (Traffic Network Control / HTTPDNS)
        ''^tnc[0-9]+-[a-z0-9-]+\.(zijieapi|snssdk|toutiaoapi)\.com$''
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
          mkSbRules' defCfg [
            {
              process_name = [
                "xmrig"
                "xmrig.exe"
              ];
            }
          ]
        ))
        (lib.mkOrder sniff_pri (
          mkSbRules' defCfg (
            rules
            ++ [
              # Block DoH (:443) used by apps (e.g. OKX) to bypass FakeIP,
              # while still allowing DoT (port 853) and local `doggo` queries
              {
                type = "logical";
                mode = "and";
                rules = [
                  {
                    domain = [ "dns.google" ];
                    domain_suffix = [ "cloudflare-dns.com" ];
                    port = [ 443 ];
                  }
                  {
                    invert = true;
                    process_name = [ "doggo" ];
                  }
                ];
              }
              # Block plain HTTP (detected by sniffing)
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
          )
        ))
        # Reject bare-IP connections (no FakeIP, reverse-mapped or sniffed domain) to common web ports.
        (lib.mkOrder (mk_sniff_pri httpdns_pri) (
          mkSbRules' defCfg [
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
